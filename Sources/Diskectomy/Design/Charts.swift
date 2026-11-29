import DiskectomyCore
import SwiftUI

struct ChartDatum: Identifiable, Equatable {
    var id: String { label }
    let label: String
    let value: Int64
    var detail: String = ""
    var color: Color = Theme.accent
}

/// Ring chart with a labelled legend. Hovering a slice or a legend row shows it in the middle.
struct DonutChart: View {
    let data: [ChartDatum]
    let title: String
    let caption: String
    var diameter: CGFloat = 190
    @State private var hovered: String?

    private var total: Double { max(1, data.reduce(0) { $0 + Double($1.value) }) }
    private var slices: [(ChartDatum, Double, Double)] {
        var at = 0.0
        return data.map { d in let span = Double(d.value) / total; defer { at += span }; return (d, at, at + span) }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2), r = min(size.width, size.height) / 2 - 3
                for (d, from, to) in slices where to > from {
                    let gap = data.count > 1 ? min(0.006, (to - from) / 4) : 0
                    let grow: CGFloat = hovered == d.label ? 3 : 0
                    var p = Path()
                    p.addArc(center: c, radius: r + grow, startAngle: .degrees((from + gap / 2) * 360 - 90), endAngle: .degrees((to - gap / 2) * 360 - 90), clockwise: false)
                    p.addArc(center: c, radius: r * 0.68, startAngle: .degrees((to - gap / 2) * 360 - 90), endAngle: .degrees((from + gap / 2) * 360 - 90), clockwise: true)
                    p.closeSubpath()
                    ctx.fill(p, with: .color(d.color.opacity(hovered == nil || hovered == d.label ? 1 : 0.35)))
                }
            }
            .frame(width: diameter, height: diameter)
            .onContinuousHover { phase in
                guard case .active(let p) = phase else { hovered = nil; return }
                let dx = p.x - diameter / 2, dy = p.y - diameter / 2, r = (dx * dx + dy * dy).squareRoot()
                var angle = atan2(dy, dx) / (2 * .pi) + 0.25
                if angle < 0 { angle += 1 }
                hovered = r > diameter * 0.3 && r < diameter / 2 ? slices.first { angle >= $0.1 && angle < $0.2 }?.0.label : nil
            }
            .overlay {
                let focus = data.first { $0.label == hovered }
                VStack(spacing: 1) {
                    Text(focus.map { Format.bytes($0.value) } ?? title).font(.system(size: 19, weight: .bold, design: .rounded).monospacedDigit()).foregroundStyle(Theme.ink)
                    Text(focus?.label ?? caption).font(Theme.small).foregroundStyle(Theme.muted).lineLimit(2).multilineTextAlignment(.center)
                }
                .frame(width: diameter * 0.6)
                .allowsHitTesting(false)
            }
            .accessibilityHidden(true)

            VStack(spacing: 2) {
                ForEach(data) { d in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 2.5).fill(d.color).frame(width: 10, height: 10)
                        Text(d.label).font(Theme.body).foregroundStyle(Theme.ink).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(Format.percent(Double(d.value) / total)).font(Theme.small.monospacedDigit()).foregroundStyle(Theme.muted)
                        Text(Format.bytes(d.value)).font(Theme.number).foregroundStyle(Theme.ink).frame(width: 78, alignment: .trailing)
                    }
                    .padding(.vertical, 3).padding(.horizontal, 6)
                    .background(RoundedRectangle(cornerRadius: 5).fill(hovered == d.label ? Theme.raised : .clear))
                    .onHover { hovered = $0 ? d.label : nil }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// Horizontal bars in one colour: the length is the only thing that carries meaning.
struct BarList: View {
    let data: [ChartDatum]
    var labelWidth: CGFloat = 170
    @State private var hovered: String?
    var body: some View {
        let top = Double(max(1, data.map(\.value).max() ?? 1))
        VStack(spacing: 3) {
            ForEach(data) { d in
                HStack(spacing: 10) {
                    Text(d.label).font(Theme.body).foregroundStyle(Theme.ink).lineLimit(1).truncationMode(.middle).frame(width: labelWidth, alignment: .leading)
                    GeometryReader { g in
                        RoundedRectangle(cornerRadius: 3).fill(d.color.opacity(hovered == nil || hovered == d.label ? 1 : 0.45))
                            .frame(width: d.value > 0 ? max(3, g.size.width * Double(d.value) / top) : 0)
                    }
                    .frame(height: 13)
                    Text(hovered == d.label && !d.detail.isEmpty ? d.detail : Format.bytes(d.value))
                        .font(Theme.number).foregroundStyle(Theme.ink).frame(width: 110, alignment: .trailing)
                }
                .padding(.vertical, 2)
                .contentShape(Rectangle())
                .onHover { hovered = $0 ? d.label : nil }
                .help("\(d.label): \(Format.bytes(d.value)) \(d.detail)")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(d.label), \(Format.bytes(d.value)) \(d.detail)")
            }
        }
    }
}

/// Vertical columns for ordered groups such as age, size or date.
struct ColumnChart: View {
    let data: [ChartDatum]
    var height: CGFloat = 170
    @State private var hovered: Int?
    var body: some View {
        let top = Double(max(1, data.map(\.value).max() ?? 1))
        VStack(alignment: .leading, spacing: 6) {
            Text(hovered.flatMap { data.indices.contains($0) ? "\(data[$0].label): \(Format.bytes(data[$0].value))  \(data[$0].detail)" : nil } ?? "Point at a column for details. Tallest: \(Format.bytes(Int64(top)))")
                .font(Theme.small.monospacedDigit()).foregroundStyle(Theme.muted)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(data.enumerated()), id: \.offset) { i, d in
                    VStack(spacing: 5) {
                        ZStack(alignment: .bottom) {
                            Color.clear
                            UnevenTop().fill(d.color.opacity(hovered == nil || hovered == i ? 1 : 0.45))
                                .frame(maxWidth: 56).frame(height: d.value > 0 ? max(3, height * Double(d.value) / top) : 0)
                        }
                        .frame(height: height)
                        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
                        Text(d.label).font(.system(size: 10.5)).foregroundStyle(Theme.muted).lineLimit(2).multilineTextAlignment(.center).frame(height: 28, alignment: .top)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .onHover { hovered = $0 ? i : nil }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(d.label), \(Format.bytes(d.value))")
                }
            }
        }
    }

    /// Rounded at the data end, square on the baseline.
    private struct UnevenTop: Shape {
        func path(in r: CGRect) -> Path {
            let c = min(4, r.height, r.width / 2)
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
            p.addQuadCurve(to: CGPoint(x: r.minX + c, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + c), control: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.closeSubpath()
            return p
        }
    }
}

struct TrendChart: View {
    let points: [(Date, Int64)]
    var height: CGFloat = 150
    @State private var hovered: Int?
    var body: some View {
        let top = Double(max(1, points.map(\.1).max() ?? 1))
        VStack(alignment: .leading, spacing: 6) {
            let focus = hovered ?? points.count - 1
            Text(points.indices.contains(focus) ? "\(points[focus].0.formatted(date: .abbreviated, time: .shortened)): \(Format.bytes(points[focus].1)) used" : "")
                .font(Theme.small.monospacedDigit()).foregroundStyle(Theme.muted)
            GeometryReader { g in
                let step = points.count > 1 ? g.size.width / Double(points.count - 1) : 0
                let at: (Int) -> CGPoint = { CGPoint(x: Double($0) * step, y: g.size.height - (g.size.height - 8) * Double(points[$0].1) / top) }
                ZStack {
                    Path { p in
                        for y in [0.0, 0.5, 1.0] { let line = 4 + (g.size.height - 4) * y; p.move(to: CGPoint(x: 0, y: line)); p.addLine(to: CGPoint(x: g.size.width, y: line)) }
                    }.stroke(Theme.line, lineWidth: 1)
                    Path { p in
                        for i in points.indices { if i == 0 { p.move(to: at(i)) } else { p.addLine(to: at(i)) } }
                    }.stroke(Theme.accent, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                    if points.indices.contains(focus) {
                        Circle().fill(Theme.accent).frame(width: 9, height: 9).overlay(Circle().stroke(Theme.surface, lineWidth: 2)).position(at(focus))
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    if case .active(let p) = phase, step > 0 { hovered = min(points.count - 1, max(0, Int((p.x / step).rounded()))) } else { hovered = nil }
                }
            }
            .frame(height: height)
            Text("The scale starts at zero. Top line: \(Format.bytes(Int64(top))).").font(.system(size: 10.5)).foregroundStyle(Theme.muted)
        }
    }
}

enum Squarify {
    /// Squarified treemap (Bruls, Huizing, van Wijk): lays rectangles in rows that stay close to square.
    static func layout(_ values: [Double], in rect: CGRect) -> [CGRect] {
        let total = values.reduce(0, +)
        guard total > 0, rect.width > 1, rect.height > 1 else { return values.map { _ in .zero } }
        let scaled = values.map { $0 / total * Double(rect.width * rect.height) }
        var out: [CGRect] = [], free = rect, start = 0
        func worst(_ row: ArraySlice<Double>, _ side: Double) -> Double {
            let sum = row.reduce(0, +)
            guard sum > 0, let hi = row.max(), let lo = row.min(), lo > 0 else { return .infinity }
            return max(side * side * hi / (sum * sum), sum * sum / (side * side * lo))
        }
        while start < scaled.count {
            let side = Double(min(free.width, free.height))
            var end = start + 1
            while end < scaled.count, worst(scaled[start...end], side) <= worst(scaled[start..<end], side) { end += 1 }
            let sum = scaled[start..<end].reduce(0, +)
            let thick = side > 0 ? sum / side : 0
            var offset = 0.0
            for v in scaled[start..<end] {
                let length = thick > 0 ? v / thick : 0
                if free.width >= free.height { out.append(CGRect(x: free.minX, y: free.minY + offset, width: thick, height: length)) }
                else { out.append(CGRect(x: free.minX + offset, y: free.minY, width: length, height: thick)) }
                offset += length
            }
            if free.width >= free.height { free = CGRect(x: free.minX + thick, y: free.minY, width: max(0, free.width - thick), height: free.height) }
            else { free = CGRect(x: free.minX, y: free.minY + thick, width: free.width, height: max(0, free.height - thick)) }
            start = end
        }
        return out
    }
}
