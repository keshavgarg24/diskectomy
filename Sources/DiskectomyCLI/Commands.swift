import DiskectomyCore
import Foundation

// MARK: - shared helpers

/// The folder everything is measured in. DISKECTOMY_HOME points it somewhere else, which is how the tool is tried out safely.
let homeFolder = ProcessInfo.processInfo.environment["DISKECTOMY_HOME"] ?? NSHomeDirectory()

/// Where history and Recovery live. A throwaway DISKECTOMY_HOME keeps its own, so trials never touch the real ones.
func dataDirectory() -> URL {
    ProcessInfo.processInfo.environment["DISKECTOMY_HOME"].map { URL(fileURLWithPath: $0 + "/Library/Application Support/Diskectomy") } ?? HistoryStore.defaultDirectory
}
func makeVault() -> Vault { Vault(directory: dataDirectory().appendingPathComponent("Recovery")) }
func makeStore() -> HistoryStore { HistoryStore(directory: dataDirectory()) }

func makeEnv() -> ScanEnvironment {
    let home = homeFolder
    let apps = AppInventory(env: ScanEnvironment(home: home)).installedApps(measure: false)
    var env = ScanEnvironment(home: home, installedAppNames: apps.map(\.name),
                              apps: apps.map { KnownApp(name: $0.name, bundleID: $0.bundleID, path: $0.url.path) })
    env.kept = SharedSettings.kept
    return env
}

func printJSON(_ object: Any) {
    guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) else { return }
    print(String(decoding: data, as: UTF8.self))
}

func scanTree(_ path: String) -> FileNode {
    let scanner = BulkScanner()
    let spinner = Spinner("Scanning")
    spinner.start()
    var root: FileNode?
    let finished = DispatchSemaphore(value: 0)
    DispatchQueue.global(qos: .userInitiated).async { root = scanner.scan(path: path); finished.signal() }
    while finished.wait(timeout: .now() + 0.12) == .timedOut {
        let p = scanner.progress
        spinner.update("Scanning \(Format.count(p.files)) files, \(Format.bytes(p.bytes))   \(Term.middleClip((p.currentPath as NSString).abbreviatingWithTildeInPath, 36))")
    }
    spinner.stop()
    return root!
}

func scanJunk(_ env: ScanEnvironment) -> [JunkCategory] {
    let spinner = Spinner("Checking")
    spinner.start()
    var scanner = JunkScanner(env: env)
    let result = scanner.scan { spinner.update("Checking \($0)") }
    spinner.stop()
    return result
}

func verdictChip(_ v: Verdict) -> String {
    switch v {
    case .remove: Term.chip("SAFE TO REMOVE", Term.mint)
    case .review: Term.chip("CHECK FIRST", Term.orange)
    case .keep: Term.chip("KEEP", Term.gray)
    }
}

func verdictColor(_ v: Verdict) -> RGB { v == .remove ? Term.mint : v == .review ? Term.orange : Term.gray }
func tilde(_ path: String) -> String { Term.safe((path as NSString).abbreviatingWithTildeInPath) }
func money(_ n: Int64) -> String { Format.bytes(n) }
func header() {
    out(Term.paint("◔ ", Term.orange, bold: true) + Term.paint("Diskectomy", Term.white, bold: true) + Term.paint("  \(AppInfo.version)  Precision removal for Mac junk.", Term.gray))
}

func label(_ s: String, _ width: Int = 18) -> String { Term.paint(Term.pad(s, width), Term.gray) }

// MARK: - status

func cmdStatus(_ args: Args) {
    let v = VolumeInfo.current()
    let vault = makeVault()
    let held = vault.items()
    let used = Double(v.used) / Double(max(1, v.total))
    let purge = Double(v.purgeable) / Double(max(1, v.total))
    if args.has("json") {
        printJSON(["total": v.total, "used": v.used, "free": v.available, "purgeable": v.purgeable,
                   "fullDiskAccess": FullDiskAccess.check(), "recoveryItems": held.count,
                   "recoveryBytes": held.reduce(0) { $0 + $1.spaceUsed }, "keepDays": SharedSettings.keepDays,
                   "keptPaths": SharedSettings.kept.count] as [String: Any])
        return
    }
    header()
    out()
    let w = Term.width - 4
    let barWidth = min(48, w - 8)
    let color = used > 0.9 ? Term.red : used > 0.75 ? Term.orange : Term.mint
    var lines: [String] = []
    lines.append(Term.paint(v.name, Term.white, bold: true) + "  " + Term.paint(Format.percent(used) + " used", color, bold: true))
    lines.append(Term.stacked([(max(0, used - purge), color), (purge, Term.teal)], width: barWidth))
    lines.append(Term.paint("\(money(v.used)) in use", Term.white) + Term.paint("  ·  ", Term.dim) + Term.paint("\(money(v.available)) free", Term.mint, bold: true)
                 + Term.paint("  ·  \(money(v.purgeable)) purgeable  ·  \(money(v.total)) total", Term.gray))
    lines.append("")
    lines.append(label("Full Disk Access") + (FullDiskAccess.check() ? Term.paint("allowed", Term.mint) : Term.paint("not allowed, scans see less", Term.orange)))
    let days = SharedSettings.keepDays
    lines.append(label("Recovery") + (days == 0 ? Term.paint("off", Term.gray)
        : "\(Format.plural(held.count, "item")) using \(money(held.reduce(0) { $0 + $1.spaceUsed }))" + Term.paint("  ·  kept \(days) days, \(SharedSettings.policy.title.lowercased()) storage", Term.gray)))
    lines.append(label("Always kept") + "\(Format.plural(SharedSettings.kept.count, "path"))")
    out(Term.panel("This Mac", lines))
    out(Term.paint("  Next: ", Term.gray) + Term.paint("diskectomy junk", Term.mint) + Term.paint(" to see what can be removed.", Term.gray))
}

// MARK: - scan, tree, top

func cmdScan(_ args: Args) {
    let path = args.positional.first.map(absolute) ?? homeFolder
    guard FileManager.default.fileExists(atPath: path) else { fail("There is nothing at \(path).") }
    let root = scanTree(path)
    let report = StorageReport.build(root)
    let limit = args.int("n", "limit", default: 10)
    if args.has("json") {
        printJSON(["path": path, "bytes": root.size, "files": root.fileCount,
                   "folders": root.children.prefix(limit).map { ["name": $0.name, "bytes": $0.size] as [String: Any] },
                   "kinds": report.kinds.map { ["kind": $0.label, "bytes": $0.bytes, "files": $0.count] as [String: Any] }] as [String: Any])
        return
    }
    header()
    out()
    let w = Term.width
    var lines = [Term.paint(money(root.size), Term.white, bold: true) + Term.paint("  in \(Format.plural(root.fileCount, "file"))  ·  \(tilde(path))", Term.gray), ""]
    let biggest = Double(max(1, root.children.first?.size ?? 1))
    let nameWidth = min(26, max(12, root.children.prefix(limit).map { $0.name.count }.max() ?? 12))
    let barWidth = max(10, w - nameWidth - 24)
    for child in root.children.prefix(limit) {
        let share = Double(child.size) / Double(max(1, root.size))
        lines.append(Term.pad((child.isDirectory ? Term.paint("▸ ", Term.teal) : "  ") + Term.clip(child.name, nameWidth), nameWidth + 2)
                     + " " + Term.bar(Double(child.size) / biggest, width: barWidth)
                     + " " + Term.pad(money(child.size), 9, right: true) + Term.paint(Term.pad(Format.percent(share), 5, right: true), Term.gray))
    }
    out(Term.panel("Where the space is", lines))
    let kinds = report.kinds.filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }.prefix(6)
    if !kinds.isEmpty {
        out(Term.heading("What it is made of"))
        let top = Double(max(1, kinds.first?.bytes ?? 1))
        let labelWidth = min(26, (kinds.map { $0.label.count }.max() ?? 12) + 2)
        for k in kinds {
            out("  " + Term.pad(Term.clip(k.label, labelWidth - 1), labelWidth) + Term.bar(Double(k.bytes) / top, width: max(10, w - labelWidth - 20)) + " " + Term.pad(money(k.bytes), 9, right: true))
        }
    }
    if let biggest = report.largestFiles.first {
        out(Term.heading("Largest file"))
        out("  \(Term.paint(money(biggest.size), Term.orange, bold: true))  \(Term.middleClip(tilde(biggest.path), w - 16))")
    }
    out("\n" + Term.paint("  Next: ", Term.gray) + Term.paint("diskectomy junk", Term.mint) + Term.paint("   what can be removed", Term.gray))
}

func cmdTree(_ args: Args) {
    let path = args.positional.first.map(absolute) ?? homeFolder
    guard FileManager.default.fileExists(atPath: path) else { fail("There is nothing at \(path).") }
    let depth = args.int("depth", default: 2), limit = args.int("n", "limit", default: 8)
    let root = scanTree(path)
    if args.has("json") {
        func node(_ n: FileNode, _ d: Int) -> [String: Any] {
            var o: [String: Any] = ["name": n.name, "bytes": n.size]
            if d < depth, n.isDirectory { o["children"] = n.children.prefix(limit).map { node($0, d + 1) } }
            return o
        }
        printJSON(node(root, 0)); return
    }
    out(Term.paint(money(root.size), Term.white, bold: true) + "  " + Term.paint(tilde(path), Term.mint, bold: true))
    func draw(_ n: FileNode, prefix: String, level: Int) {
        let kids = Array(n.children.prefix(limit))
        for (i, child) in kids.enumerated() {
            let last = i == kids.count - 1
            let branch = Term.unicode ? (last ? "└─ " : "├─ ") : (last ? "`- " : "|- ")
            let share = Double(child.size) / Double(max(1, root.size))
            let nameWidth = max(12, min(34, Term.width - prefix.count - 3 - 36))
            let name = Term.clip(child.name, nameWidth)
            out(Term.paint(prefix + branch, Term.dim) + Term.pad(child.isDirectory ? Term.paint(name, Term.white) : Term.paint(name, Term.gray), nameWidth + 2)
                + Term.pad(money(child.size), 10, right: true) + "  " + Term.bar(share * 2, width: 16) + Term.paint(" " + Format.percent(share), Term.gray))
            if level < depth, child.isDirectory { draw(child, prefix: prefix + (last ? "   " : (Term.unicode ? "│  " : "|  ")), level: level + 1) }
        }
        if n.children.count > kids.count {
            out(Term.paint(prefix + "   … \(n.children.count - kids.count) more", Term.dim))
        }
    }
    draw(root, prefix: "", level: 1)
}

func cmdTop(_ args: Args) {
    let path = args.positional.first.map(absolute) ?? homeFolder
    guard FileManager.default.fileExists(atPath: path) else { fail("There is nothing at \(path).") }
    let limit = args.int("n", "limit", default: 15)
    let minimum = args.value("min").flatMap(parseSize) ?? 50_000_000
    let root = scanTree(path)
    var files: [FileNode] = []
    root.walk { n in if n.isDirectory { return n.size >= minimum }; if n.size >= minimum { files.append(n) }; return false }
    files.sort { $0.size > $1.size }
    if args.has("json") { printJSON(files.prefix(limit).map { ["path": $0.path, "bytes": $0.size] as [String: Any] }); return }
    if files.isEmpty { out(Term.paint("No files larger than \(money(minimum)).", Term.gray)); return }
    let w = Term.width
    out(Term.rule("Largest files in \(tilde(path))"))
    let top = Double(files[0].size)
    for f in files.prefix(limit) {
        out(Term.pad(money(f.size), 10, right: true) + "  " + Term.bar(Double(f.size) / top, width: 12) + "  " + Term.middleClip(tilde(f.path), w - 28))
    }
}

// MARK: - junk

func summarize(_ cats: [JunkCategory]) -> [(Verdict, Int64, Int)] {
    Verdict.allCases.map { v in
        let items = cats.flatMap(\.items).filter { $0.assessment.verdict == v }
        return (v, items.reduce(0) { $0 + $1.size }, items.count)
    }
}

func cmdJunk(_ args: Args) {
    let env = makeEnv()
    let cats = scanJunk(env)
    if args.has("json") {
        printJSON(["categories": cats.map { c in
            ["id": c.id, "name": c.name, "bytes": c.size, "selectedBytes": c.selectedSize,
             "items": c.items.map { i in ["path": i.url.path, "bytes": i.size, "verdict": i.assessment.verdict.title, "selected": i.selected,
                                          "reason": i.assessment.headline] as [String: Any] }] as [String: Any]
        }] as [String: Any])
        return
    }
    header()
    out()
    let totals = summarize(cats)
    let all = Double(max(1, totals.reduce(0) { $0 + $1.1 }))
    var lines = wrap("Every item gets one of three answers. Only “Safe to remove” is ever ticked for you.", width: Term.width - 4).map { Term.paint($0, Term.gray) } + [""]
    for (v, bytes, count) in totals {
        let mark = v == .remove ? "✔" : v == .review ? "●" : "○"
        lines.append(Term.paint(mark + " ", verdictColor(v), bold: true) + Term.pad(v.title, 16)
                     + Term.pad(money(bytes), 10, right: true) + "  " + Term.bar(Double(bytes) / all, width: max(8, min(22, Term.width - 46)), fill: verdictColor(v))
                     + Term.paint("  \(Format.plural(count, "item"))", Term.gray))
    }
    out(Term.panel("Diagnosis", lines))
    if cats.isEmpty { out(Term.paint("\n  Nothing worth removing was found.", Term.gray)); return }
    out(Term.heading("By category"))
    let nameWidth = min(30, max(14, Term.width - 52), cats.map { $0.name.count }.max() ?? 20)
    let showID = Term.width >= 100
    for c in cats {
        let safe = c.size(of: .remove)
        out("  " + Term.pad(Term.clip(c.name, nameWidth), nameWidth + 1) + Term.pad(money(c.size), 10, right: true) + "  "
            + Term.stacked([(Double(safe) / Double(max(1, c.size)), Term.mint), (Double(c.size(of: .review)) / Double(max(1, c.size)), Term.orange)], width: 14)
            + Term.paint("  \(Format.plural(c.items.count, "item"))", Term.gray) + (showID ? Term.paint("  id: \(c.id)", Term.dim) : ""))
        if args.has("all") || args.has("items") {
            for i in c.items.prefix(args.int("items", default: 6)) {
                let dot = Term.paint(i.selected ? "◉" : "○", verdictColor(i.assessment.verdict))
                out("      \(dot) " + Term.pad(money(i.size), 9, right: true) + "  " + Term.middleClip(tilde(i.url.path), Term.width - 26))
            }
        }
    }
    let selected = cats.reduce(0) { $0 + $1.selectedSize }
    out("\n  " + Term.paint(money(selected), Term.mint, bold: true) + " is safe to remove right now.")
    out("  " + Term.paint("diskectomy clean --dry-run", Term.mint) + Term.paint(" shows exactly what would go.", Term.gray))
}

// MARK: - explain

func cmdExplain(_ args: Args) {
    guard let given = args.positional.first else { fail("Say which file or folder to explain.", hint: "diskectomy explain ~/Library/Caches") }
    let path = absolute(given)
    guard FileManager.default.fileExists(atPath: path) else { fail("There is nothing at \(path).") }
    let env = makeEnv()
    let spinner = Spinner("Looking at \(tilde(path))")
    spinner.start()
    let item = Inspector.inspect(URL(fileURLWithPath: path), env: env)
    spinner.stop()
    if args.has("json") {
        printJSON(["path": path, "bytes": item.size, "verdict": item.assessment.verdict.title, "advice": item.advice,
                   "reasons": item.assessment.reasons.map { ["layer": $0.layer.rawValue, "text": $0.text] },
                   "title": item.explanation?.title ?? "", "whatItIs": item.explanation?.whatItIs ?? ""] as [String: Any])
        return
    }
    let w = Term.width, inner = w - 4
    var lines = [verdictChip(item.assessment.verdict) + " " + Term.paint(item.assessment.confidence.title + "  ·  " + money(item.size), Term.gray), ""]
    lines += wrap(item.advice, width: inner).map { Term.paint($0, Term.white, bold: true) }
    if let x = item.explanation {
        lines.append("")
        for (name, text) in [("What it is", x.whatItIs), ("Why it exists", x.whyItExists), ("If you remove it", x.ifRemoved), ("Getting it back", x.howToGetItBack)] {
            let wrapped = wrap(text, width: inner - 18)
            for (n, line) in wrapped.enumerated() { lines.append(label(n == 0 ? name : "", 18) + line) }
        }
    }
    lines.append("")
    for r in item.assessment.reasons.prefix(4) {
        for (n, line) in wrap(r.text, width: inner - 18).enumerated() { lines.append(label(n == 0 ? r.layer.rawValue : "", 18) + line) }
    }
    if let f = item.facts {
        if let app = f.ownerApp { lines.append(label("Belongs to", 18) + Term.safe(app) + (f.ownerInstalled == false ? Term.paint(" (not installed)", Term.orange) : "")) }
        if let d = item.modified { lines.append(label("Last changed", 18) + Format.relativeDate(d)) }
        if let d = f.lastOpened { lines.append(label("Last opened", 18) + Format.relativeDate(d)) }
        lines.append(label("Holds", 18) + Format.plural(f.measure.fileCount, "file"))
    }
    out(Term.panel(Term.safe(item.explanation?.title ?? item.name), lines))
}

// MARK: - clean

func cmdClean(_ args: Args) {
    let env = makeEnv()
    let cats = scanJunk(env)
    let only = args.value("category").map { Set($0.split(separator: ",").map(String.init)) }
    var requests: [RemovalRequest] = []
    var rows: [(String, Int64, String)] = []
    for c in cats where only == nil || only!.contains(c.id) {
        for i in c.items where i.selectable && (i.selected || only != nil && args.has("include-review")) {
            requests.append(RemovalRequest(i, category: c.name))
            rows.append((c.name, i.size, tilde(i.url.path)))
        }
    }
    let total = requests.reduce(0) { $0 + $1.size }
    guard !requests.isEmpty else { out(Term.paint("Nothing is safe to remove right now.", Term.gray)); return }
    let days = args.int("days", default: SharedSettings.keepDays), policy = VaultPolicy(rawValue: args.value("policy") ?? "") ?? SharedSettings.policy
    header()
    out()
    var lines: [String] = []
    for (name, size, path) in rows.sorted(by: { $0.1 > $1.1 }).prefix(args.has("all") ? 200 : 12) {
        lines.append(Term.paint("◉ ", Term.mint) + Term.pad(money(size), 9, right: true) + "  " + Term.pad(Term.clip(name, 20), 21) + Term.paint(Term.middleClip(path, Term.width - 44), Term.gray))
    }
    if rows.count > 12, !args.has("all") { lines.append(Term.paint("… \(rows.count - 12) more (use --all to list every one)", Term.dim)) }
    out(Term.panel("\(Format.plural(requests.count, "item")), \(money(total))", lines))
    let recovery = days > 0 ? "Everything can be restored for \(days) days (\(policy.title.lowercased()) storage)." : "Recovery is off: items go to the Trash or are deleted."
    out(Term.paint("  " + recovery, Term.gray))
    if args.has("dry-run", "n") && !args.has("yes") { out(Term.paint("\n  Dry run. Nothing was removed.", Term.mint, bold: true)); return }
    if !args.has("yes", "y") {
        guard isatty(STDIN_FILENO) != 0 else { fail("This needs a person to confirm.", hint: "Run it in a terminal, or add --yes.") }
        print(Term.paint("\n  Remove \(money(total))? ", Term.white, bold: true) + Term.paint("[y/N] ", Term.gray), terminator: "")
        guard let answer = readLine()?.lowercased(), answer == "y" || answer == "yes" else { out(Term.paint("  Cancelled. Nothing was removed.", Term.gray)); return }
    }
    let before = VolumeInfo.current().available
    let started = Date()
    let spinner = Spinner("Removing")
    spinner.start()
    let remover = Remover(env: env, vault: days > 0 ? makeVault() : nil, keepDays: days, policy: policy)
    let outcomes = remover.remove(requests) { _, name in spinner.update("Removing \(name)") }
    spinner.stop()
    let store = makeStore()
    let session = CleanSession(date: started, origin: "Command line", outcomes: outcomes, freeBefore: before, freeAfter: VolumeInfo.current().available)
    store.add(session)
    let skipped = outcomes.filter { $0.status == .skipped || $0.status == .failed }
    out()
    out(Term.paint("✔ ", Term.mint, bold: true) + Term.paint("Removed \(Format.plural(session.removedCount, "item"))", Term.white, bold: true))
    out("  " + label("Space given back") + Term.paint(money(session.freed), Term.mint, bold: true))
    if session.held > 0 { out("  " + label("Kept in Recovery") + "\(money(session.held)) for \(days) days") }
    if session.trashed > 0 { out("  " + label("In the Trash") + money(session.trashed)) }
    for s in skipped.prefix(8) { out(Term.paint("  ! ", Term.orange) + "\(Term.safe(s.request.name)): " + Term.paint(Term.safe(s.message ?? "not removed"), Term.gray)) }
}

// MARK: - keep

func cmdKeep(_ args: Args) {
    let sub = args.positional.first ?? "list"
    var kept = SharedSettings.kept
    switch sub {
    case "add", "remove":
        guard args.positional.count > 1 else { fail("Say which path.", hint: "diskectomy keep add ~/Library/Caches/com.example.app") }
        for p in args.positional.dropFirst() {
            let path = absolute(p)
            if sub == "add" { kept.insert(path) } else { kept.remove(path) }
            out(Term.paint(sub == "add" ? "✔ keeping " : "✔ no longer keeping ", Term.mint) + tilde(path))
        }
        SharedSettings.kept = kept
    default:
        if args.has("json") { printJSON(kept.sorted()); return }
        if kept.isEmpty { out(Term.paint("Nothing is on the always-keep list.", Term.gray)) }
        for p in kept.sorted() { out(Term.paint("○ ", Term.gray) + tilde(p)) }
    }
}

// MARK: - recover

func cmdRecover(_ args: Args) {
    let vault = makeVault()
    let sub = args.positional.first ?? "list"
    let items = vault.items()
    func find(_ key: String) -> [HeldItem] {
        if key == "all" { return items }
        return items.filter { $0.id.uuidString.lowercased().hasPrefix(key.lowercased()) || $0.name == key }
    }
    switch sub {
    case "list":
        if args.has("json") {
            printJSON(items.map { ["id": $0.id.uuidString, "name": $0.name, "path": $0.originalPath, "bytes": $0.bytes, "spaceUsed": $0.spaceUsed,
                                   "storage": $0.kind.rawValue, "expires": ISO8601DateFormatter().string(from: $0.expiresAt)] as [String: Any] })
            return
        }
        guard !items.isEmpty else { out(Term.paint("Recovery is empty.", Term.gray)); return }
        let total = items.reduce(0) { $0 + $1.spaceUsed }
        out(Term.paint("\(Format.plural(items.count, "item")) using \(money(total)) of recovery space", Term.gray))
        out(Term.paint(Term.pad("ID", 10) + Term.pad("NAME", 30) + Term.pad("SIZE", 10, right: true) + "  " + Term.pad("KEPT AS", 18) + "LEFT", Term.gray, bold: true))
        for i in items {
            let days = max(0, Int((i.expiresAt.timeIntervalSinceNow / 86_400).rounded(.up)))
            out(Term.paint(Term.pad(String(i.id.uuidString.prefix(8)).lowercased(), 10), Term.mint) + Term.pad(Term.clip(i.name, 28), 30)
                + Term.pad(money(i.bytes), 10, right: true) + "  " + Term.paint(Term.pad(i.kind == .recipe ? "rebuilds itself" : i.kind == .compressed ? "compressed \(money(i.spaceUsed))" : "whole", 18), i.kind == .moved ? Term.gray : Term.mint)
                + "\(days)d")
        }
    case "restore":
        guard args.positional.count > 1 else { fail("Say which item, or all.", hint: "diskectomy recover restore a1b2c3d4") }
        let chosen = find(args.positional[1]).filter(\.restorable)
        guard !chosen.isEmpty else { fail("No matching item that can be restored.") }
        let wall = makeEnv().guardWall
        for item in chosen {
            do { let url = try vault.restore(item, guardWall: wall); out(Term.paint("✔ restored ", Term.mint) + tilde(url.path)) }
            catch { out(Term.paint("✗ ", Term.red) + "\(Term.safe(item.name)): \(Term.safe(error.localizedDescription))") }
        }
    case "purge":
        guard args.positional.count > 1 else { fail("Say which item, expired or all.", hint: "diskectomy recover purge expired") }
        let key = args.positional[1]
        let chosen = key == "expired" ? items.filter { $0.expiresAt <= Date() } : find(key)
        guard !chosen.isEmpty else { out(Term.paint("Nothing to delete.", Term.gray)); return }
        let size = chosen.reduce(0) { $0 + $1.spaceUsed }
        if !args.has("yes", "y") {
            guard isatty(STDIN_FILENO) != 0 else { fail("This needs a person to confirm.", hint: "Add --yes.") }
            print(Term.paint("Delete \(Format.plural(chosen.count, "item")) for good, freeing \(money(size))? [y/N] ", Term.white), terminator: "")
            guard let a = readLine()?.lowercased(), a == "y" || a == "yes" else { out(Term.paint("Cancelled.", Term.gray)); return }
        }
        let freed = (try? vault.purge(Set(chosen.map(\.id)))) ?? 0
        out(Term.paint("✔ ", Term.mint) + "Freed \(money(freed)).")
    default: fail("Unknown recover command “\(sub)”.", hint: "Use list, restore or purge.")
    }
}

// MARK: - history, apps, photos, snapshots

func cmdHistory(_ args: Args) {
    let store = makeStore()
    if args.has("csv") { print(store.csv(), terminator: ""); return }
    let sessions = store.data.sessions.prefix(args.int("n", "limit", default: 10))
    if args.has("json") {
        printJSON(sessions.map { ["date": ISO8601DateFormatter().string(from: $0.date), "origin": $0.origin, "freed": $0.freed, "held": $0.held, "trashed": $0.trashed, "items": $0.removedCount] as [String: Any] }); return
    }
    guard !sessions.isEmpty else { out(Term.paint("Nothing has been removed yet.", Term.gray)); return }
    out(Term.paint("Total given back: ", Term.gray) + Term.paint(money(store.totalFreed), Term.mint, bold: true))
    out(Term.paint(Term.pad("WHEN", 25) + Term.pad("FROM", 16) + Term.pad("ITEMS", 7, right: true) + Term.pad("FREED", 11, right: true) + Term.pad("RECOVERY", 11, right: true), Term.gray, bold: true))
    for s in sessions {
        out(Term.pad(s.date.formatted(date: .abbreviated, time: .shortened), 25) + Term.pad(Term.clip(s.origin, 15), 16) + Term.pad("\(s.removedCount)", 7, right: true)
            + Term.paint(Term.pad(money(s.freed), 11, right: true), Term.mint) + Term.pad(s.held > 0 ? money(s.held) : "-", 11, right: true))
    }
}

func cmdApps(_ args: Args) {
    let spinner = Spinner("Measuring apps")
    spinner.start()
    let apps = AppInventory(env: ScanEnvironment(home: homeFolder)).installedApps().filter { !$0.isApple }.sorted { $0.size > $1.size }
    spinner.stop()
    let limit = args.int("n", "limit", default: 15)
    if args.has("json") { printJSON(apps.prefix(limit).map { ["name": $0.name, "bundleID": $0.bundleID, "bytes": $0.size] as [String: Any] }); return }
    let top = Double(max(1, apps.first?.size ?? 1))
    for a in apps.prefix(limit) { out(Term.pad(money(a.size), 10, right: true) + "  " + Term.bar(Double(a.size) / top, width: 14) + "  " + Term.clip(a.name, max(10, Term.width - 30))) }
}

func cmdPhotos(_ args: Args) {
    let env = makeEnv()
    let spinner = Spinner("Looking for pictures")
    spinner.start()
    let groups = PhotoFinder(env: env).find { spinner.update($0) }
    spinner.stop()
    let limit = args.int("n", "limit", default: 8)
    if args.has("json") {
        printJSON(groups.map { g in ["reclaimable": g.reclaimable, "keep": g.keeper.url.path, "extras": g.extras.map(\.url.path)] as [String: Any] }); return
    }
    guard !groups.isEmpty else { out(Term.paint("No similar pictures found in Pictures, Desktop or Downloads.", Term.gray)); return }
    out(Term.paint("\(Format.plural(groups.count, "group")) of similar pictures, \(money(groups.reduce(0) { $0 + $1.reclaimable })) in the extra copies", Term.gray))
    for g in groups.prefix(limit) {
        out("\n" + Term.chip("KEEP", Term.mint) + " " + Term.middleClip(tilde(g.keeper.url.path), Term.width - 38) + Term.paint("  \(g.keeper.width)×\(g.keeper.height), \(money(g.keeper.bytes))", Term.gray))
        for p in g.extras { out(Term.paint("  ○ ", Term.orange) + Term.middleClip(tilde(p.url.path), Term.width - 40) + Term.paint("  \(p.width)×\(p.height), \(money(p.bytes))", Term.gray)) }
    }
    out(Term.paint("\n  Open the app to review and remove them: nothing is selected for you.", Term.gray))
}

func cmdSnapshots(_ args: Args) {
    let list = LocalSnapshot.list()
    if args.has("json") { printJSON(list.map { ["id": $0.id] }); return }
    guard !list.isEmpty else { out(Term.paint("No local Time Machine snapshots.", Term.gray)); return }
    for s in list { out(Term.paint("◷ ", Term.mint) + s.id + Term.paint(s.date.map { "   \(Format.relativeDate($0))" } ?? "", Term.gray)) }
    out(Term.paint("\n  Removing snapshots needs your administrator password: use the app (Snapshots).", Term.gray))
}

// MARK: - watch, doctor

func cmdWatch(_ args: Args) {
    var history: [Double] = []
    out(Term.paint("Watching free space. Press Control-C to stop.", Term.gray))
    while true {
        let v = VolumeInfo.current()
        history.append(Double(v.used))
        if history.count > 40 { history.removeFirst() }
        let used = Double(v.used) / Double(max(1, v.total))
        let low = history.min() ?? 0
        let line = "\r\u{1B}[2K" + Term.paint(Format.percent(used), used > 0.9 ? Term.red : Term.mint, bold: true) + " used  "
            + Term.bar(used, width: 24, fill: used > 0.9 ? Term.red : Term.mint) + "  " + Term.paint("\(money(v.available)) free", Term.white)
            + "  " + Term.sparkline(history.map { $0 - low })
        FileHandle.standardOutput.write(Data(line.utf8))
        sleep(2)
    }
}

func cmdDoctor(_ args: Args) {
    func row(_ ok: Bool?, _ name: String, _ detail: String) {
        let mark = ok == true ? Term.paint("✔", Term.mint, bold: true) : ok == false ? Term.paint("!", Term.orange, bold: true) : Term.paint("·", Term.gray)
        for (n, line) in wrap(detail, width: max(20, Term.width - 26)).enumerated() {
            out((n == 0 ? " \(mark) " + Term.pad(name, 20) : String(repeating: " ", count: 24)) + Term.paint(line, Term.gray))
        }
    }
    header()
    out()
    let v = VolumeInfo.current()
    row(true, "macOS", ProcessInfo.processInfo.operatingSystemVersionString)
    row(FullDiskAccess.check(), "Full Disk Access", FullDiskAccess.check() ? "allowed" : "not allowed: scans cannot see Mail, Messages or some app data")
    row(Double(v.available) / Double(max(1, v.total)) > 0.1, "Free space", "\(money(v.available)) of \(money(v.total))")
    let dir = dataDirectory()
    row(FileManager.default.isWritableFile(atPath: dir.path) || !FileManager.default.fileExists(atPath: dir.path), "History folder", tilde(dir.path))
    let held = makeVault().items()
    row(true, "Recovery", "\(Format.plural(held.count, "item")), kept \(SharedSettings.keepDays) days, \(SharedSettings.policy.title.lowercased()) storage")
    row(nil, "Always kept", Format.plural(SharedSettings.kept.count, "path"))
    row(FileManager.default.fileExists(atPath: "/usr/bin/aa"), "Compression tool", "/usr/bin/aa (Apple Archive)")
    if let ai = OnDeviceAssistant.availabilityNote { row(OnDeviceAssistant.isAvailable, "On-device AI", ai) }
}

// MARK: - ask (on-device AI)

func cmdAsk(_ args: Args) {
    guard !args.positional.isEmpty else { fail("Ask a question.", hint: "diskectomy ask \"what is using the most space that I can safely remove?\"") }
    guard OnDeviceAssistant.isAvailable else { fail("The on-device assistant is not available: \(OnDeviceAssistant.availabilityNote ?? "unknown").") }
    let question = args.positional.joined(separator: " ")
    let env = makeEnv()
    let cats = scanJunk(env)
    let facts = OnDeviceAssistant.facts(volume: VolumeInfo.current(), categories: cats, held: makeVault().items(), kept: SharedSettings.kept.count)
    let spinner = Spinner("Thinking on this Mac")
    spinner.start()
    var reply: Result<String, Error> = .failure(OnDeviceAssistant.Failure.unavailable)
    let done = DispatchSemaphore(value: 0)
    Task { do { reply = .success(try await OnDeviceAssistant.answer(question, facts: facts)) } catch { reply = .failure(error) }; done.signal() }
    done.wait()
    spinner.stop()
    switch reply {
    case .success(let text):
        out(Term.panel("Answer", wrap(text, width: Term.width - 4)))
        out(Term.paint("  Written by Apple's on-device model from the facts of this check. It can be wrong, and it never removes anything.", Term.dim))
    case .failure(let error): fail(error.localizedDescription)
    }
}
