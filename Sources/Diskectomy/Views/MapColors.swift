import DiskectomyCore
import SwiftUI

/// What the storage map is coloured by.
enum MapColorMode: String, CaseIterable, Identifiable {
    case folder, kind, age, cleanable
    var id: String { rawValue }
    var title: String {
        switch self { case .folder: "Folder"; case .kind: "Type"; case .age: "Age"; case .cleanable: "Cleanable" }
    }
    var hint: String {
        switch self {
        case .folder: "Each top-level folder has its own colour."
        case .kind: "Colours show what the files are."
        case .age: "Colours show how long ago things last changed."
        case .cleanable: "Orange is safe to remove. Amber needs a look. Run a check on Overview to fill this in."
        }
    }
}

private let slice = Color(red: 1.0, green: 0.54, blue: 0.24)

struct MapPainter {
    var mode: MapColorMode
    /// Paths of items the last check judged, by verdict.
    var safe: [String] = []
    var review: [String] = []
    var now = Date()

    init(mode: MapColorMode, junk: [JunkItem]) {
        self.mode = mode
        safe = junk.filter { $0.assessment.verdict == .remove }.map(\.url.path)
        review = junk.filter { $0.assessment.verdict == .review }.map(\.url.path)
    }

    private static let kindColors: [FileKind: Color] = [
        .developer: Theme.series(0), .caches: Theme.series(3), .apps: Theme.series(4), .video: Theme.series(7),
        .photos: Theme.series(2), .audio: Theme.series(6), .documents: Theme.series(1),
        .archives: Color(hue: 0.07, saturation: 0.55, brightness: 0.62), .other: Theme.otherSeries,
    ]

    private static let ageSteps: [(String, Color)] = [
        ("Past month", Color(hue: 0.42, saturation: 0.65, brightness: 0.78)),
        ("Past 6 months", Color(hue: 0.22, saturation: 0.7, brightness: 0.85)),
        ("Past year", Color(hue: 0.11, saturation: 0.8, brightness: 0.92)),
        ("Older", Color(hue: 0.0, saturation: 0.65, brightness: 0.75)),
    ]
    private static let unknownAge = Color(white: 0.62)
    private static let neutral = Color(white: 0.7).opacity(0.5)

    var legend: [(Color, String)] {
        switch mode {
        case .folder: []
        case .kind: FileKind.allCases.map { (Self.kindColors[$0] ?? Theme.otherSeries, $0.rawValue) }
        case .age: Self.ageSteps.map { ($0.1, $0.0) } + [(Self.unknownAge, "Unknown")]
        case .cleanable: [(slice, "Safe to remove"), (Color(hue: 0.12, saturation: 0.75, brightness: 0.93), "Check first"), (slice.opacity(0.35), "Holds something cleanable"), (Self.neutral, "Everything else")]
        }
    }

    func color(_ node: FileNode) -> Color? {
        switch mode {
        case .folder: return nil
        case .kind: return Self.kindColors[FileKind.guess(node)] ?? Theme.otherSeries
        case .age:
            let newest = ([node.modified] + node.children.map(\.modified)).compactMap { $0 }.max()
            guard let newest else { return Self.unknownAge }
            let days = now.timeIntervalSince(newest) / 86_400
            return days < 30 ? Self.ageSteps[0].1 : days < 182 ? Self.ageSteps[1].1 : days < 365 ? Self.ageSteps[2].1 : Self.ageSteps[3].1
        case .cleanable:
            let path = node.path
            func inside(_ list: [String]) -> Bool { list.contains { path == $0 || path.hasPrefix($0 + "/") } }
            if inside(safe) { return slice }
            if inside(review) { return Color(hue: 0.12, saturation: 0.75, brightness: 0.93) }
            let prefix = path.hasSuffix("/") ? path : path + "/"
            if node.isDirectory, (safe + review).contains(where: { $0.hasPrefix(prefix) }) { return slice.opacity(0.35) }
            return Self.neutral
        }
    }

    func tints(_ arcs: [Arc]) -> [Int: Color] {
        guard mode != .folder else { return [:] }
        var out: [Int: Color] = [:]
        for arc in arcs {
            if let node = arc.node, let c = color(node) { out[arc.id] = c }
            else if case .small = arc.kind { out[arc.id] = Self.neutral }
        }
        return out
    }
}

struct MapLegend: View {
    let painter: MapPainter
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                Text(painter.mode.hint).font(Theme.small).foregroundStyle(Theme.muted)
                ForEach(Array(painter.legend.enumerated()), id: \.offset) { _, entry in
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 3).fill(entry.0).frame(width: 11, height: 11)
                        Text(entry.1).font(Theme.small)
                    }
                    .fixedSize()
                }
            }
        }
    }
}
