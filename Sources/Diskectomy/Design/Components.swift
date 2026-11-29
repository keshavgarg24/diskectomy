import DiskectomyCore
import SwiftUI

struct DKButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, danger, quiet }
    var kind: Kind = .secondary
    var large = false
    func makeBody(configuration: Configuration) -> some View { Face(kind: kind, large: large, configuration: configuration) }

    private struct Face: View {
        let kind: Kind, large: Bool
        let configuration: Configuration
        @Environment(\.isEnabled) private var enabled
        @State private var hover = false
        var body: some View {
            let filled = kind == .primary || kind == .danger
            let tint = kind == .danger ? Theme.danger : Theme.accent
            configuration.label
                .font(.system(size: large ? 14 : 12.5, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .padding(.horizontal, large ? 18 : 12).padding(.vertical, large ? 9 : 6)
                .foregroundStyle(filled ? Theme.onAccent : kind == .quiet ? Theme.accent : Theme.ink)
                .background(RoundedRectangle(cornerRadius: 7).fill(filled ? tint : hover ? Theme.raised : kind == .quiet ? .clear : Theme.surface))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(kind == .secondary ? Theme.line : .clear))
                .brightness(filled && hover ? 0.05 : 0)
                .opacity(!enabled ? 0.45 : configuration.isPressed ? 0.75 : 1)
                .contentShape(Rectangle())
                .onHover { hover = $0 }
        }
    }
}

extension ButtonStyle where Self == DKButtonStyle {
    static var dkPrimary: DKButtonStyle { DKButtonStyle(kind: .primary) }
    static var dkPrimaryLarge: DKButtonStyle { DKButtonStyle(kind: .primary, large: true) }
    static var dk: DKButtonStyle { DKButtonStyle() }
    static var dkLarge: DKButtonStyle { DKButtonStyle(large: true) }
    static var dkDanger: DKButtonStyle { DKButtonStyle(kind: .danger) }
    static var dkQuiet: DKButtonStyle { DKButtonStyle(kind: .quiet) }
}

struct DKCheckbox: View {
    enum State { case on, off, mixed }
    let state: State
    var disabled = false
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 5).fill(state == .off ? Theme.surface : Theme.accent)
                RoundedRectangle(cornerRadius: 5).strokeBorder(state == .off ? Theme.muted.opacity(0.55) : .clear, lineWidth: 1.4)
                if disabled { Image(systemName: "lock.fill").font(.system(size: 8)).foregroundStyle(Theme.muted) }
                else if state != .off { Image(systemName: state == .on ? "checkmark" : "minus").font(.system(size: 9, weight: .heavy)).foregroundStyle(Theme.onAccent) }
            }
            .frame(width: 17, height: 17)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(label)
        .accessibilityValue(disabled ? "Locked" : state == .on ? "Selected" : state == .mixed ? "Partly selected" : "Not selected")
    }
}

struct Panel<Content: View>: View {
    var title: String? = nil
    var note: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.heading).foregroundStyle(Theme.ink)
                    if let note { Text(note).font(Theme.small).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true) }
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.line))
    }
}

struct PageHeader<Actions: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var actions: Actions
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.display).foregroundStyle(Theme.ink)
                Text(subtitle).font(Theme.body).foregroundStyle(Theme.muted).lineLimit(2)
            }
            Spacer(minLength: 12)
            actions
        }
        .padding(.horizontal, 24).padding(.top, 22).padding(.bottom, 14)
    }
}

struct VerdictBadge: View {
    let verdict: Verdict
    var body: some View {
        Label(verdict.title, systemImage: Theme.symbol(verdict))
            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.color(verdict))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Capsule().fill(Theme.color(verdict).opacity(0.13)))
            .fixedSize()
    }
}

/// Explains a verdict: each reason with the layer of the advisor that raised it.
struct VerdictDetail: View {
    let name: String
    let path: String
    let assessment: Assessment
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text(name).font(Theme.heading).lineLimit(2); Spacer(); VerdictBadge(verdict: assessment.verdict) }
            Text(path).font(Theme.small).foregroundStyle(Theme.muted).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            Divider()
            ForEach(Array(assessment.reasons.enumerated()), id: \.offset) { _, reason in
                VStack(alignment: .leading, spacing: 1) {
                    Text(reason.layer.rawValue).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Theme.muted)
                    Text(reason.text).font(Theme.body).fixedSize(horizontal: false, vertical: true)
                }
            }
            if !assessment.consequence.isEmpty {
                Divider()
                Text("If you remove it: \(assessment.consequence)").font(Theme.body).fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(16)
        .frame(width: 360)
    }
}

struct WhyButton: View {
    let name: String
    let path: String
    let assessment: Assessment
    @State private var open = false
    var body: some View {
        Button { open.toggle() } label: { Image(systemName: "info.circle").foregroundStyle(Theme.muted) }
            .buttonStyle(.plain)
            .help("Why this verdict?")
            .accessibilityLabel("Why \(assessment.verdict.title) for \(name)")
            .popover(isPresented: $open, arrowEdge: .leading) { VerdictDetail(name: name, path: path, assessment: assessment) }
    }
}

struct IconButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    var body: some View {
        Button(action: action) { Image(systemName: symbol).foregroundStyle(Theme.muted).frame(width: 20, height: 20) }
            .buttonStyle(.plain).help(help).accessibilityLabel(help)
    }
}

struct Segments<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(Value, String)]
    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, title in
                Button { selection = value } label: {
                    Text(title).font(.system(size: 12, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 11).padding(.vertical, 5)
                        .foregroundStyle(selection == value ? Theme.onAccent : Theme.ink)
                        .background(RoundedRectangle(cornerRadius: 6).fill(selection == value ? Theme.accent : .clear))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == value ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line))
        .fixedSize()
    }
}

struct SearchField: View {
    @Binding var text: String
    let prompt: String
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
            TextField(prompt, text: $text).textFieldStyle(.plain).font(Theme.body)
            if !text.isEmpty { IconButton(symbol: "xmark.circle.fill", help: "Clear search") { text = "" } }
        }
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.line))
    }
}

struct EmptyState: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: () -> Void = {}
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 34, weight: .light)).foregroundStyle(Theme.accent)
            Text(title).font(Theme.heading).foregroundStyle(Theme.ink)
            Text(message).font(Theme.body).foregroundStyle(Theme.muted).multilineTextAlignment(.center).frame(maxWidth: 400)
            if let actionTitle { Button(actionTitle, action: action).buttonStyle(.dkPrimaryLarge).padding(.top, 6) }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct Working: View {
    let title: String
    var detail: String = ""
    var body: some View {
        VStack(spacing: 10) {
            ProgressView().controlSize(.large)
            Text(title).font(Theme.heading)
            Text(detail).font(Theme.small).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle).frame(maxWidth: 460)
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct Meter: View {
    let fraction: Double
    var color: Color = Theme.accent
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3).fill(Theme.line.opacity(0.6))
                RoundedRectangle(cornerRadius: 3).fill(color).frame(width: max(2, g.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Lets a file or folder be dragged to the removal tray, or out to Finder.
    func draggableFile(_ url: URL) -> some View { onDrag { NSItemProvider(object: url as NSURL) } }
}
