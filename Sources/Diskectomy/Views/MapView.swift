import DiskectomyCore
import SwiftUI

/// Scan controls shared by the screens that need a disk scan.
struct ScanButtons: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if model.isScanning {
            Text("\(Format.count(model.progress.files)) files, \(Format.bytes(model.progress.bytes))").font(Theme.number).foregroundStyle(Theme.muted)
            Button("Stop scan") { model.cancelScan() }.buttonStyle(.dk)
        } else {
            Button("Scan home") { model.startScan(.home) }.buttonStyle(.dk)
            Button("Whole disk") { model.startScan(.disk) }.buttonStyle(.dk)
            Button("Folder…") { model.chooseFolder() }.buttonStyle(.dk)
        }
    }
}

struct NeedsScan: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if model.isScanning { Working(title: "Scanning \(model.target.title.lowercased())", detail: model.progress.currentPath) }
        else {
            EmptyState(symbol: "stethoscope", title: "No scan yet", message: "A scan measures every folder so you can see where the space went. It only reads names and sizes.", actionTitle: "Scan home folder") { model.startScan(.home) }
        }
    }
}

struct StoppedBanner: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if model.scanWasStopped {
            Label("This scan was stopped early. Folder sizes are incomplete.", systemImage: "exclamationmark.triangle.fill")
                .font(Theme.small.weight(.semibold)).foregroundStyle(Theme.caution)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.bottom, 8)
        }
    }
}

struct MapView: View {
    @EnvironmentObject private var model: AppModel
    enum Style { case rings, blocks }
    @State private var style: Style = .rings
    @State private var colorMode: MapColorMode = .folder
    @State private var tints: [Int: Color] = [:]
    @State private var previousTints: [Int: Color] = [:]
    @State private var zoom: FileNode?
    @State private var hovered: Arc?
    @State private var arcs: [Arc] = []
    @State private var previousArcs: [Arc] = []
    @State private var previousRoot: FileNode?
    @State private var morph: MorphTransform?
    @State private var progress: Double = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var current: FileNode? { zoom ?? model.root }
    private var painter: MapPainter { MapPainter(mode: colorMode, junk: model.allJunk) }
    private var wholeDisk: Bool { model.target == .disk }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Storage map", subtitle: "Bigger shape, more space. Click a folder to go in. Drag anything onto the tray to set it aside.") { ScanButtons() }
            StoppedBanner()
            if let root = model.root, let node = current, !model.isScanning {
                HStack(spacing: 10) {
                    Segments(selection: $style, options: [(.rings, "Rings"), (.blocks, "Blocks")])
                    crumbs(node, root)
                    Spacer()
                    Text("Colour by").font(Theme.small).foregroundStyle(Theme.muted)
                    Segments(selection: $colorMode, options: MapColorMode.allCases.map { ($0, $0.title) })
                }
                .padding(.horizontal, 24).padding(.bottom, 6)
                MapLegend(painter: painter).padding(.horizontal, 26).padding(.bottom, 8)
                HStack(spacing: 14) {
                    Panel {
                        if style == .rings {
                            SunburstView(root: node, arcs: arcs, previousArcs: previousArcs, transform: morph, progress: progress,
                                         centerTitle: Format.bytes(node.size), toTints: tints, fromTints: previousTints, hovered: $hovered,
                                         onSelect: { go($0) }, onUp: { if let p = node.parent { go(p) } })
                        } else {
                            TreemapView(root: node, painter: painter) { go($0) }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    list(node).frame(width: 330)
                }
                .padding(.horizontal, 24).padding(.bottom, 20)
            } else {
                NeedsScan()
            }
        }
        .foregroundStyle(Theme.ink)
        .onAppear {
            #if DEBUG
            if let m = ProcessInfo.processInfo.environment["DISKECTOMY_MAPMODE"], let mode = MapColorMode(rawValue: m) { colorMode = mode }
            if ProcessInfo.processInfo.environment["DISKECTOMY_MAPSTYLE"] == "blocks" { style = .blocks }
            #endif
            relayout()
        }
        .onChange(of: model.root?.id) { _ in zoom = nil; previousArcs = []; previousRoot = nil; relayout() }
        .onChange(of: zoom?.id) { _ in relayout(animated: true) }
        .onChange(of: colorMode) { _ in retint() }
        .onChange(of: model.junk.count) { _ in retint() }
    }

    private func go(_ node: FileNode) {
        guard node.isDirectory else { return }
        hovered = nil
        zoom = node === model.root ? nil : node
    }

    private func retint() {
        previousTints = tints
        tints = painter.tints(arcs)
    }

    private func relayout(animated: Bool = false) {
        guard let node = current else { arcs = []; return }
        let old = arcs, oldRoot = previousRoot
        let oldTints = tints
        let hidden = wholeDisk ? max(0, model.volume.used - (model.root?.size ?? 0)) : 0
        let fresh = wholeDisk && node.parent == nil && model.volume.total > 0
            ? SunburstLayout.arcs(for: node, usedFraction: Double(node.size) / Double(model.volume.total), hiddenBytes: hidden, capacity: model.volume.total)
            : SunburstLayout.arcs(for: node)
        // The chosen folder grows into the centre. With Reduce Motion on, the rings simply swap.
        if animated, !reduceMotion, let oldRoot, !old.isEmpty {
            var instant = Transaction(); instant.disablesAnimations = true
            withTransaction(instant) {
                previousArcs = old
                morph = MorphTransform.between(from: old, fromRoot: oldRoot, to: fresh, toRoot: node)
                progress = 0
                arcs = fresh
            }
            withAnimation(.spring(response: 0.55, dampingFraction: 1)) { progress = 1 }
        } else {
            previousArcs = []; morph = nil; progress = 1; arcs = fresh
        }
        previousTints = oldTints
        tints = painter.tints(arcs)
        previousRoot = node
    }

    private func crumbs(_ node: FileNode, _ root: FileNode) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 3) {
                ForEach(node.ancestors + [node]) { n in
                    Button(n === root ? model.target.title : n.name) { go(n) }.buttonStyle(.dkQuiet)
                    if n !== node { Image(systemName: "chevron.right").font(.system(size: 9)).foregroundStyle(Theme.muted) }
                }
            }
        }
    }

    private func list(_ node: FileNode) -> some View {
        Panel(title: node.parent == nil ? model.target.title : node.name, note: "\(Format.bytes(node.size)) in \(Format.plural(node.fileCount, "file"))") {
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(node.children.prefix(200)) { child in
                        HStack(spacing: 8) {
                            if let c = painter.color(child) { RoundedRectangle(cornerRadius: 2).fill(c).frame(width: 4, height: 28) }
                            Image(systemName: child.isDirectory ? "folder.fill" : "doc").foregroundStyle(child.isDirectory ? Theme.accent : Theme.muted).frame(width: 16)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(child.name).font(Theme.body).lineLimit(1).truncationMode(.middle)
                                Meter(fraction: Double(child.size) / Double(max(1, node.size)))
                            }
                            Text(Format.bytes(child.size)).font(Theme.number).frame(width: 72, alignment: .trailing)
                            IconButton(symbol: "questionmark.circle", help: "What is \(child.name)? Should it go?") { model.inspect(child.url) }
                            IconButton(symbol: "tray.and.arrow.down", help: "Add \(child.name) to the removal tray") { model.addToTray([child.url]) }
                        }
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                        .onTapGesture { if child.isDirectory { go(child) } }
                        .onHover { inside in hovered = inside ? arcs.first { $0.depth == 1 && $0.node === child } : nil }
                        .draggableFile(child.url)
                        .contextMenu {
                            if child.isDirectory { Button("Open in Map") { go(child) } }
                            Button("Show in Finder") { SystemSettings.reveal(child.url) }
                            Button("Add to Removal Tray") { model.addToTray([child.url]) }
                        }
                    }
                    if node.children.count > 200 { Text("\(node.children.count - 200) smaller items not listed").font(Theme.small).foregroundStyle(Theme.muted) }
                }
            }
            if wholeDisk, node.parent == nil {
                Text("Not visible to the scan: \(Format.bytes(max(0, model.volume.used - node.size))). This includes protected system data and snapshots.")
                    .font(Theme.small).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Treemap of one folder, with the next level drawn inside each block.
struct TreemapView: View {
    @EnvironmentObject private var model: AppModel
    let root: FileNode
    var painter: MapPainter = MapPainter(mode: .folder, junk: [])
    let open: (FileNode) -> Void
    @State private var hovered: Int?
    @State private var pointer = CGPoint.zero

    var body: some View {
        GeometryReader { geo in
            let nodes = Array(root.children.prefix(60).filter { $0.size > 0 })
            let rects = Squarify.layout(nodes.map { Double($0.size) }, in: CGRect(origin: .zero, size: geo.size))
            let hit: (CGPoint) -> Int? = { p in rects.firstIndex { $0.contains(p) } }
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    for (i, node) in nodes.enumerated() {
                        let r = rects[i].insetBy(dx: 1, dy: 1)
                        guard r.width > 1, r.height > 1 else { continue }
                        let tint = painter.color(node) ?? (node.isDirectory ? Theme.series(i % 8) : Theme.otherSeries)
                        let shape = Path(roundedRect: r, cornerRadius: 4)
                        let strong = painter.mode != .folder
                        ctx.fill(shape, with: .color(tint.opacity(hovered == i ? 0.6 : strong ? 0.42 : 0.24)))
                        ctx.stroke(shape, with: .color(tint), lineWidth: hovered == i ? 2 : 1)
                        guard r.width > 64, r.height > 30 else { continue }
                        var label = ctx
                        label.clip(to: Path(r.insetBy(dx: 5, dy: 3)))
                        label.draw(Text(node.name).font(.system(size: 11.5, weight: .semibold)).foregroundColor(Theme.ink), at: CGPoint(x: r.minX + 6, y: r.minY + 4), anchor: .topLeading)
                        label.draw(Text(Format.bytes(node.size)).font(.system(size: 10.5)).foregroundColor(Theme.ink), at: CGPoint(x: r.minX + 6, y: r.minY + 19), anchor: .topLeading)
                        let inner = CGRect(x: r.minX + 4, y: r.minY + 36, width: r.width - 8, height: r.height - 40)
                        guard inner.width > 30, inner.height > 24 else { continue }
                        let kids = Array(node.children.prefix(24).filter { $0.size > 0 })
                        for (j, kr) in Squarify.layout(kids.map { Double($0.size) }, in: inner).enumerated() where kr.width > 3 && kr.height > 3 {
                            let block = Path(roundedRect: kr.insetBy(dx: 1, dy: 1), cornerRadius: 3)
                            ctx.fill(block, with: .color((painter.color(kids[j]) ?? tint).opacity(strong ? 0.75 : 0.28)))
                            if kr.width > 70, kr.height > 18 {
                                var small = ctx
                                small.clip(to: block)
                                small.draw(Text(kids[j].name).font(.system(size: 10)).foregroundColor(Theme.ink), at: CGPoint(x: kr.minX + 5, y: kr.minY + 3), anchor: .topLeading)
                            }
                        }
                    }
                }
                if let i = hovered, nodes.indices.contains(i) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(nodes[i].name).font(Theme.body.weight(.semibold)).lineLimit(1)
                        Text("\(Format.bytes(nodes[i].size)), \(Format.percent(Double(nodes[i].size) / Double(max(1, root.size)))) of this folder").font(Theme.small).foregroundStyle(Theme.muted)
                    }
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.line))
                    .frame(maxWidth: 260, alignment: .leading)
                    .offset(x: min(pointer.x + 14, max(0, geo.size.width - 270)), y: min(pointer.y + 14, max(0, geo.size.height - 52)))
                    .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case .active(let p) = phase { pointer = p; hovered = hit(p) } else { hovered = nil }
            }
            .onTapGesture { if let i = hovered, nodes.indices.contains(i) { if nodes[i].isDirectory { hovered = nil; open(nodes[i]) } } }
            .onDrag { hovered.flatMap { nodes.indices.contains($0) ? NSItemProvider(object: nodes[$0].url as NSURL) : nil } ?? NSItemProvider() }
        }
        .accessibilityLabel("Block map of \(root.name). The list beside it has the same information.")
    }
}
