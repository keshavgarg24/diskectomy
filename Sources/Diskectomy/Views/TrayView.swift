import DiskectomyCore
import SwiftUI

/// The removal tray: items collected from any screen, each with the advisor's verdict.
struct TrayView: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Image(systemName: "tray.full.fill").foregroundStyle(Theme.accent)
                Text("Removal tray: \(Format.plural(model.collector.count, "item")), \(Format.bytes(model.collector.total))").font(Theme.heading)
                Spacer()
                Button("Empty tray") { model.collector.clear() }.buttonStyle(.dkQuiet)
                Button("Review and move to Trash") { model.trashTray() }.buttonStyle(.dkPrimary)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) { ForEach(model.collector.items) { TrayChip(item: $0) } }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(Theme.surface)
        .overlay(alignment: .top) { Rectangle().fill(Theme.accent).frame(height: 2) }
    }
}

private struct TrayChip: View {
    @EnvironmentObject private var model: AppModel
    let item: CollectorItem
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: Theme.symbol(item.assessment.verdict)).foregroundStyle(Theme.color(item.assessment.verdict)).help(item.assessment.verdict.title)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name).font(.system(size: 12, weight: .medium)).lineLimit(1).frame(maxWidth: 160, alignment: .leading).fixedSize()
                Text("\(Format.bytes(item.size)), \(item.assessment.verdict.title.lowercased())").font(.system(size: 10.5)).foregroundStyle(Theme.muted)
            }
            WhyButton(name: item.name, path: item.url.path, assessment: item.assessment)
            IconButton(symbol: "xmark", help: "Take \(item.name) out of the tray") { model.collector.remove(item.id) }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.raised))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line))
    }
}
