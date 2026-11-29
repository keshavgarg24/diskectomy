import AppKit
import DiskectomyCore
import SwiftUI

/// Operating theatre palette: clinical surfaces, surgical scrub green, iodine for caution. Flat colour only.
enum Theme {
    static func dynamic(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let v = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255,
                           blue: CGFloat(v & 255) / 255, alpha: 1)
        })
    }

    static let canvas = dynamic(0xEEF3F2, 0x0F1716)
    static let surface = dynamic(0xFFFFFF, 0x182422)
    static let raised = dynamic(0xF5F8F7, 0x1F2E2B)
    static let sidebar = dynamic(0x0E3B36, 0x0A201D)
    static let ink = dynamic(0x10211F, 0xE8F1EF)
    static let muted = dynamic(0x51635F, 0x9DB1AC)
    static let line = dynamic(0xD5DFDC, 0x2C3E3A)
    static let accent = dynamic(0x0B7A68, 0x35C2A6)
    static let onAccent = dynamic(0xFFFFFF, 0x06221D)
    static let caution = dynamic(0x9A5200, 0xF0A640)
    static let danger = dynamic(0xB3261E, 0xFF8A80)
    static let held = dynamic(0x4A5A86, 0x9FB0E0)

    /// Chart series in a fixed, colour-blind-checked order.
    static let series: [Color] = [
        dynamic(0x2A78D6, 0x3987E5), dynamic(0xEB6834, 0xD95926), dynamic(0x1BAF7A, 0x199E70), dynamic(0xEDA100, 0xC98500),
        dynamic(0xE87BA4, 0xD55181), dynamic(0x008300, 0x0CA30C), dynamic(0x6250D6, 0x9085E9), dynamic(0xE34948, 0xE66767),
    ]
    static let otherSeries = dynamic(0x9AA8A5, 0x62736F)
    static func series(_ i: Int) -> Color { i < series.count ? series[i] : otherSeries }

    static let display = Font.system(size: 26, weight: .bold, design: .rounded)
    static let heading = Font.system(size: 15, weight: .semibold, design: .rounded)
    static let figure = Font.system(size: 28, weight: .semibold, design: .rounded).monospacedDigit()
    static let body = Font.system(size: 13)
    static let small = Font.system(size: 11.5)
    static let number = Font.system(size: 12.5, weight: .medium).monospacedDigit()

    static func color(_ verdict: Verdict) -> Color {
        switch verdict { case .remove: accent; case .review: caution; case .keep: held }
    }
    static func symbol(_ verdict: Verdict) -> String {
        switch verdict { case .remove: "scissors"; case .review: "eye"; case .keep: "lock.fill" }
    }
}

enum Brand {
    static let name = "Diskectomy"
    static let tagline = "Precision removal for Mac junk."
    static let promise = "Cut the junk. Keep what matters."
    static let author = "Keshav Garg"
    static let website = URL(string: "https://keshavgarg.com")!
    static let github = URL(string: "https://github.com/keshavgarg24")!
    static let repository = URL(string: "https://github.com/keshavgarg24/diskectomy")!
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0" }
}

/// The logo mark: a disk with one clean wedge taken out.
struct LogoMark: View {
    var body: some View {
        Canvas { ctx, size in
            let side = min(size.width, size.height), c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = side * 0.46
            var disc = Path()
            disc.move(to: c)
            disc.addArc(center: c, radius: r, startAngle: .degrees(-12), endAngle: .degrees(-62), clockwise: false)
            disc.closeSubpath()
            ctx.fill(disc, with: .color(Color(red: 0.92, green: 0.97, blue: 0.96)))
            let off = CGPoint(x: c.x + side * 0.065, y: c.y - side * 0.05)
            var wedge = Path()
            wedge.move(to: off)
            wedge.addArc(center: off, radius: r * 0.92, startAngle: .degrees(-58), endAngle: .degrees(-16), clockwise: false)
            wedge.closeSubpath()
            ctx.fill(wedge, with: .color(Color(red: 1, green: 0.54, blue: 0.24)))
            let hub = Path(ellipseIn: CGRect(x: c.x - r * 0.24, y: c.y - r * 0.24, width: r * 0.48, height: r * 0.48))
            ctx.fill(hub, with: .color(Color(red: 0.05, green: 0.23, blue: 0.21)))
        }
        .accessibilityLabel(Brand.name)
    }
}
