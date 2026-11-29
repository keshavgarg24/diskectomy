import DiskectomyCore
import Foundation

// A small check runner (XCTest needs full Xcode). Everything happens inside a throwaway fake home folder,
// and no check ever uses the real Trash.
var failures = 0, passed = 0
func check(_ condition: @autoclosure () -> Bool, _ what: String, line: Int = #line) {
    if condition() { passed += 1 } else { failures += 1; print("FAIL line \(line): \(what)") }
}

// `DiskectomyChecks --audit` lists what the engine would say about this Mac. It only reads.
if CommandLine.arguments.contains("--audit") {
    let env = ScanEnvironment(installedAppNames: AppInventory(env: ScanEnvironment()).installedApps(measure: false).map(\.name))
    var scanner = JunkScanner(env: env)
    let started = Date()
    var mark = Date(), label = "setup"
    let categories = scanner.scan { next in
        print(String(format: "time %6.1f s  %@", Date().timeIntervalSince(mark), label)); mark = Date(); label = next
    }
    print(String(format: "time %6.1f s  %@", Date().timeIntervalSince(mark), label))
    print("\nEVERY ITEM SELECTED BY DEFAULT")
    for item in categories.flatMap(\.items).filter(\.selected).sorted(by: { $0.size > $1.size }) { print("  \(Format.bytes(item.size))  \(env.relative(item.url.path))") }
    for category in categories {
        print("\n\(category.name): \(Format.bytes(category.size))")
        for item in category.items.prefix(14) {
            print("  \(item.selected ? "[x]" : "[ ]") \(item.assessment.verdict.title.padding(toLength: 15, withPad: " ", startingAt: 0)) \(Format.bytes(item.size))  \(env.relative(item.url.path))\n        \(item.assessment.headline)")
        }
        if category.items.count > 14 { print("  … \(category.items.count - 14) more") }
    }
    let selected = categories.reduce(0) { $0 + $1.selectedSize }
    print("\nSelected by default: \(Format.bytes(selected)). Took \(String(format: "%.1f", Date().timeIntervalSince(started))) s.")
    exit(0)
}

let fm = FileManager.default
let base = fm.temporaryDirectory.appendingPathComponent("diskectomy-checks-\(UUID().uuidString)")
try fm.createDirectory(at: base, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: base) }
let home = base.appendingPathComponent("home").path

func file(_ rel: String, _ bytes: Int = 20_000, daysOld: Double = 0) {
    let url = URL(fileURLWithPath: home + "/" + rel)
    try! fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try! Data(repeating: 7, count: bytes).write(to: url)
    if daysOld > 0 { try! fm.setAttributes([.modificationDate: Date().addingTimeInterval(-daysOld * 86_400)], ofItemAtPath: url.path) }
}
func url(_ rel: String) -> URL { URL(fileURLWithPath: home + "/" + rel) }
func exists(_ rel: String) -> Bool { fm.fileExists(atPath: home + "/" + rel) }

// Scanner
let scan = base.appendingPathComponent("scan")
try fm.createDirectory(at: scan.appendingPathComponent("a/b"), withIntermediateDirectories: true)
try Data(repeating: 1, count: 300_000).write(to: scan.appendingPathComponent("a/one.bin"))
try Data(repeating: 2, count: 120_000).write(to: scan.appendingPathComponent("a/b/two.bin"))
try Data(repeating: 3, count: 8_000).write(to: scan.appendingPathComponent("three.bin"))
try fm.linkItem(at: scan.appendingPathComponent("a/one.bin"), to: scan.appendingPathComponent("link.bin"))
try fm.createSymbolicLink(at: scan.appendingPathComponent("sym"), withDestinationURL: scan.appendingPathComponent("a"))
let tree = BulkScanner().scan(path: scan.path)
let du = Shell.run("/usr/bin/du", ["-sk", scan.path]).output.split(separator: "\t").first.flatMap { Int64($0) } ?? -1
check(tree.fileCount == 3, "hard link counted once, symlink ignored (got \(tree.fileCount))")
check(tree.size == du * 1024, "size matches du: \(tree.size) vs \(du * 1024)")
check(DirectorySize.of(scan.appendingPathComponent("sym").path) == 0, "a symlink has no size")
let report = StorageReport.build(tree)
check(report.kinds.reduce(0) { $0 + $1.bytes } == tree.size, "report kinds add up to the total")
check(report.ages.reduce(0) { $0 + $1.count } == tree.fileCount, "report ages cover every file")

// Model wiring
check(Features.names == Features.trainedNames, "feature order matches the trained weights")

// Fake home
file("Library/Caches/com.example.editor/data.cache")
file("Library/Caches/com.example.chat/blob.cache")
file("Library/Caches/CloudKit/state.db")
file("Library/Caches/go-build/x.o")
file("Library/Logs/Editor/run.log")
file("Library/Logs/DiagnosticReports/crash.ips")
file(".cache/pip/wheel.bin")
file(".cache/huggingface/token", 40)
file(".cache/huggingface/hub/model.bin")
file(".cache/mystery/thesis.docx"); file(".cache/mystery/photo.jpg"); file(".cache/mystery/notes.pages")
file(".Trash/old.txt")
file("Library/Application Support/SomeApp/Default/Code Cache/a.blob")
file("Library/Application Support/SomeApp/Default/settings.json")
file("Library/Application Support/Writer/Default/Cache/a.docx"); file("Library/Application Support/Writer/Default/Cache/b.docx")
file("Library/Application Support/Writer/Default/Cache/c.pages")
file("Downloads/ExampleTool-2.0.dmg", daysOld: 60)
file("Downloads/Mystery.dmg", daysOld: 60)
file("Documents/site/package.json", 200, daysOld: 200)
file("Documents/site/node_modules/lib/index.js", 6_000_000)
file("Documents/other/node_modules/lib/index.js", 6_000_000)   // no package.json beside it
file(".ssh/id_ed25519", 400)
for (folder, device, day) in [("phone-old", "AAA", 1.0), ("phone-new", "AAA", 9.0), ("ipad", "BBB", 2.0)] {
    let dir = "Library/Application Support/MobileSync/Backup/" + folder
    file(dir + "/Manifest.db")
    NSDictionary(dictionary: ["Target Identifier": device, "Device Name": folder,
                              "Last Backup Date": Date(timeIntervalSince1970: day * 86_400)]).write(toFile: home + "/" + dir + "/Info.plist", atomically: true)
}

var open: [RunningApp] = [RunningApp(bundleID: "com.example.chat", name: "Chat")]
let env = ScanEnvironment(home: home, installedAppNames: ["Example Tool"], runningApps: { open })

// Protection wall
let wall = env.guardWall
for rel in ["", "Library", "Documents", "Downloads", ".cache", ".Trash", "Library/Caches", "Library/Application Support",
            ".ssh", ".ssh/id_ed25519", "library/keychains/login.keychain-db", "Library/Mobile Documents/x",
            "Library/Messages/chat.db", "Pictures/Mine.photoslibrary/originals/a.jpg"] {
    check(!wall.allows(rel.isEmpty ? URL(fileURLWithPath: home) : url(rel)), "protected: ~/\(rel)")
}
for path in ["/", "/System", "/Library/Caches/x", "/usr/bin/true", "/Applications", "/Applications/Safari.app",
             "/System/Applications/Mail.app", "/Users", "/private/var/vm/swapfile0"] {
    check(!wall.allows(URL(fileURLWithPath: path)), "protected: \(path)")
}
check(wall.allows(url("Library/Caches/com.example.editor")), "a cache is allowed")
check(wall.allows(URL(fileURLWithPath: "/Applications/Example.app")), "a third-party app is allowed")
check(!wall.allows(URL(fileURLWithPath: home + "/Library/Caches/../../.ssh")), "dot-dot is refused")
try fm.createSymbolicLink(atPath: home + "/Library/Caches/sneaky", withDestinationPath: home + "/.ssh")
check(!wall.allows(url("Library/Caches/sneaky/id_ed25519")), "a linked parent cannot reach a sealed folder")

// Junk scan and advice
var scanner = JunkScanner(env: env)
let categories = scanner.scan()
let all = categories.flatMap(\.items)
func found(_ suffix: String) -> JunkItem? { all.first { $0.url.path.hasSuffix(suffix) } }

check(Set(all.map(\.id)).count == all.count, "no path is listed twice")
check(!all.contains { a in all.contains { b in a.id != b.id && b.id.hasPrefix(a.id + "/") } }, "no item is nested in another")
check(found("/Library/Caches/com.example.editor")?.selected == true, "an ordinary cache is selected")
check(found("/Library/Caches/com.example.chat")?.selected == false, "the cache of an open app is not selected")
check(found("/Library/Caches/CloudKit")?.assessment.verdict == .keep, "iCloud cache is kept")
check(all.filter { $0.url.path.hasSuffix("/go-build") }.count == 1, "Go cache appears once")
check(found("/.cache") == nil, "~/.cache is never offered as a whole")
check(found("/.cache/pip")?.selected == true, "pip cache is selected")
check(found("/.cache/huggingface")?.selected == false, "the folder holding a token is not selected")
check(found("/.cache/huggingface")?.assessment.reasons.contains { $0.text.contains("token") } == true, "the token is explained")
check(found("/.cache/mystery")?.assessment.verdict == .keep, "unknown folder full of documents is kept")
check(all.filter { $0.url.path.contains("/.Trash/") }.allSatisfy { !$0.selected }, "Trash is never preselected")
check(found("/Logs/DiagnosticReports")?.assessment.verdict == .keep, "crash reports are kept")
check(found("/Default/Code Cache")?.selected == true, "hidden app cache is found")
check(found("/Writer/Default/Cache")?.selected == false, "a folder called Cache that holds documents is not selected")
check(found("settings.json") == nil, "app settings are not junk")
check(found("ExampleTool-2.0.dmg")?.selected == true, "old installer of an installed app is selected")
check(found("Mystery.dmg")?.selected == false, "unmatched installer needs review")
check(found("/site/node_modules")?.assessment.verdict == .review, "node_modules is review only")
check(found("/other/node_modules") == nil, "no manifest, no offer")
check(found("/Backup/phone-new")?.assessment.verdict == .keep, "newest phone backup is kept")
check(found("/Backup/ipad")?.assessment.verdict == .keep, "the only iPad backup is kept")
check(found("/Backup/phone-old")?.assessment.verdict == .review, "older backup needs review")
check(found("/Backup/phone-old")?.selected == false, "older backup is not preselected")
check(all.filter(\.selected).allSatisfy { $0.assessment.verdict == .remove }, "only safe items are preselected")

// The model can raise caution but never grant "remove"
let advisor = Advisor(env: env)
file("Library/Caches/zzz-unknown/tmp/a.tmp"); file("Library/Caches/zzz-unknown/tmp/b.tmp")
check(advisor.assess(url("Library/Caches/zzz-unknown"), known: nil).verdict != .remove, "an unknown folder is never marked safe")
let documents = JunkModel.score(Features.vector(relativePath: "Documents/Thesis", profile: ContentProfile.sample(url(".cache/mystery")), ageDays: 3))
let junk = JunkModel.score(Features.vector(relativePath: "Library/Caches/thing-cache", profile: ContentProfile.sample(url("Library/Caches/zzz-unknown")), ageDays: 200))
check(documents < 0.2 && junk > 0.8, "model separates documents (\(documents)) from cache files (\(junk))")

// Removal
let remover = Remover(env: env)
check(!remover.mayDeletePermanently(url("Documents/site")), "documents can never be deleted permanently")
check(!remover.mayDeletePermanently(url("Library/Application Support/SomeApp")), "app data can never be deleted permanently")
check(remover.mayDeletePermanently(url("Library/Application Support/SomeApp/Default/Code Cache")), "hidden cache can")
check(!remover.mayDeletePermanently(URL(fileURLWithPath: "/Applications/Example.app")), "apps only go to the Trash")
func request(_ item: JunkItem) -> RemovalRequest { RemovalRequest(item, category: "check") }
let editor = found("/Library/Caches/com.example.editor")!
open.append(RunningApp(bundleID: "com.example.editor", name: "Editor"))
check(remover.remove([request(editor)])[0].status == .skipped && exists("Library/Caches/com.example.editor"), "app opened after the scan: skipped")
open.removeLast()
check(remover.remove([request(editor)])[0].status == .removed && !exists("Library/Caches/com.example.editor"), "cache removed")
check(remover.remove([request(editor)])[0].status == .skipped, "removing twice is harmless")
let ssh = RemovalRequest(name: "ssh", url: url(".ssh/id_ed25519"), size: 400, mode: .permanent, category: "check")
check(remover.remove([ssh])[0].status == .skipped && exists(".ssh/id_ed25519"), "protected file survives a direct request")
file("Library/Containers/com.example.box/Data/Library/Caches/one.bin")
let boxed = RemovalRequest(name: "box", url: url("Library/Containers/com.example.box/Data/Library/Caches"), size: 1, mode: .permanent, category: "check", contentsOnly: true)
check(remover.remove([boxed])[0].status == .removed && exists("Library/Containers/com.example.box/Data/Library/Caches")
      && !exists("Library/Containers/com.example.box/Data/Library/Caches/one.bin"), "contents removed, folder kept")

// Leftovers and uninstall
file("Library/Preferences/org.gone.tool.plist")
let inventory = AppInventory(env: env, isRegistered: { _ in false })
let leftovers = inventory.leftovers(installed: [])
check(leftovers.contains { $0.bundleID == "org.gone.tool" }, "leftover found")
check(leftovers.flatMap(\.items).allSatisfy { !$0.selected }, "leftovers are never preselected")
file("Library/Application Support/Example Tool/x.dat"); file("Library/Caches/com.vendor.exampletool/y.dat")
let related = inventory.relatedFiles(for: InstalledApp(name: "Example Tool", bundleID: "com.vendor.exampletool", url: URL(fileURLWithPath: "/Applications/Example Tool.app"), size: 0))
check(related.first { $0.url.path.hasSuffix("com.vendor.exampletool") }?.selected == true, "ID match is selected")
check(related.first { $0.url.path.hasSuffix("Support/Example Tool") }?.selected == false, "name-only match is not")

// Collector
var collector = Collector()
let safe = Assessment(verdict: .review, reasons: [])
let blocked = Assessment(verdict: .keep, reasons: [Reason(.guardWall, "no")], removable: false)
collector.add(CollectorItem(url: url("a/b/c"), size: 1, isDirectory: false, assessment: safe))
collector.add(CollectorItem(url: url("a/b"), size: 5, isDirectory: true, assessment: safe))
check(collector.count == 1 && collector.total == 5, "a folder absorbs its contents")
check(collector.add(CollectorItem(url: url("a/b/d"), size: 1, isDirectory: false, assessment: safe)) == .alreadyIncluded, "child already included")
check(collector.add(CollectorItem(url: url(".ssh"), size: 1, isDirectory: true, assessment: blocked)) == .rejected("no"), "protected items are refused")

// History
let store = HistoryStore(directory: base.appendingPathComponent("history"))
let outcomes = remover.remove([request(found("/.cache/pip")!)])
store.add(CleanSession(date: Date(), origin: "Clean up", outcomes: outcomes, freeBefore: 1, freeAfter: 2))
let reopened = HistoryStore(directory: base.appendingPathComponent("history"))
check(reopened.data.sessions.count == 1 && reopened.totalFreed > 0 && reopened.totalTrashed == 0, "history survives a restart")
check(reopened.csv().contains("Clean up"), "history exports to CSV")
try Data("not json".utf8).write(to: reopened.file)
let broken = HistoryStore(directory: base.appendingPathComponent("history"))
check(broken.problem != nil && broken.data.sessions.isEmpty, "a damaged history file is set aside, not overwritten")

// Snapshots
let snaps = LocalSnapshot.parse("Snapshots for disk /:\ncom.apple.TimeMachine.2026-09-13-120000.local\ncom.apple.os.update-ABC\ncom.apple.TimeMachine.bad;rm.local\n")
check(snaps.count == 3 && snaps[0].stamp == "2026-09-13-120000" && snaps[1].stamp == nil && snaps[2].stamp == nil, "only a real date can reach the admin command")

print("\(passed) checks passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
