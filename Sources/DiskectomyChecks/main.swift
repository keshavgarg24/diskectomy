import CoreGraphics
import CryptoKit
import DiskectomyCore
import Foundation
import ImageIO
import UniformTypeIdentifiers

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
var processes: [String] = []
let env = ScanEnvironment(home: home, installedAppNames: ["Example Tool"], runningApps: { open }, runningProcesses: { processes })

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

// Explanations and facts
check(all.allSatisfy { $0.explanation != nil && $0.facts != nil }, "every found item is explained")
check(found("/Library/Caches/com.example.editor")?.explanation?.importance == Importance.none, "a cache is disposable")
check(found("/Backup/phone-old")?.explanation?.title == "iPhone or iPad backup", "a backup is named in plain words")
check((found("/Backup/phone-old")?.facts?.measure.fileCount ?? 0) == 2, "files are counted")
check(DataGuide.explain(relativePath: "Documents/Thesis", owner: nil, isDirectory: true).importance == .high, "personal folders are important")

// Running command line tools
file("Library/Caches/pip/w.bin")
processes = ["/usr/bin/python3 /usr/local/bin/pip install x"]
check(Advisor(env: env).assess(url("Library/Caches/pip"), known: KnownLocation(.remove, "x", consequence: "y", trusted: true)).verdict == .review, "a running tool raises caution")
check(remover.remove([RemovalRequest(name: "pip", url: url("Library/Caches/pip"), size: 1, mode: .permanent, category: "check")])[0].status == .skipped, "a running tool blocks removal")
processes = []

// An item that gained a login file after the check is not removed
file("Library/Caches/com.example.later/a.cache")
var later = RemovalRequest(name: "later", url: url("Library/Caches/com.example.later"), size: 1, mode: .permanent, category: "check")
later.recheck = KnownLocation(.remove, "App cache.", consequence: "Slower.")
file("Library/Caches/com.example.later/id_rsa", 100)
check(remover.remove([later])[0].status == .skipped && exists("Library/Caches/com.example.later/id_rsa"), "changed since the check: skipped")

// Recovery
let vault = Vault(directory: base.appendingPathComponent("vault"))
let keeper = Remover(env: env, vault: vault, keepDays: 30, policy: .fast)
file("Library/Caches/com.example.keep/a.cache")
let keepRequest = RemovalRequest(name: "keep", url: url("Library/Caches/com.example.keep"), size: 20_000, mode: .permanent, category: "check")
check(keeper.remove([keepRequest])[0].mode == .held && !exists("Library/Caches/com.example.keep"), "removed items are held")
check(vault.items().count == 1, "the held item is listed")
file("Library/Caches/com.example.keep/new.cache")
let back = try vault.restore(vault.items()[0], guardWall: env.guardWall)
check(fm.fileExists(atPath: back.path + "/a.cache") && exists("Library/Caches/com.example.keep/new.cache"), "restore never overwrites")
check(vault.items().isEmpty, "a restored item leaves the list")
_ = keeper.remove([keepRequest])
check(vault.purgeExpired(now: Date()) == 0 && vault.items().count == 1, "nothing expires early")
check(vault.purgeExpired(now: Date().addingTimeInterval(31 * 86_400)) > 0 && vault.items().isEmpty, "expired items are deleted")
check(keeper.remove([ssh])[0].status == .skipped && exists(".ssh/id_ed25519"), "recovery does not get past protection")
file("Library/Caches/com.example.bad/a.cache")
try Data("junk".utf8).write(to: base.appendingPathComponent("vault/index.json"))
let refused = keeper.remove([RemovalRequest(name: "bad", url: url("Library/Caches/com.example.bad"), size: 1, mode: .permanent, category: "check")])[0]
check(refused.status == .failed && exists("Library/Caches/com.example.bad/a.cache"), "a damaged recovery list never loses data")

// Recovery storage: rebuildable data keeps nothing, other items are compressed, everything is checked on the way back
try? fm.removeItem(at: base.appendingPathComponent("vault/index.json"))
let thrifty = Remover(env: env, vault: vault, keepDays: 90)
file("Library/Caches/com.example.rebuild/a.cache", 400_000)
let ghost = thrifty.remove([RemovalRequest(name: "rebuild", url: url("Library/Caches/com.example.rebuild"), size: 400_000, mode: .permanent, category: "check")])[0]
let ghostItem = vault.items().first { $0.name == "com.example.rebuild" }
check(ghost.mode == .held && ghost.kept == 0 && ghostItem?.kind == .recipe && !exists("Library/Caches/com.example.rebuild"), "rebuildable data keeps nothing")
check(ghostItem?.rebuild?.isEmpty == false && ghostItem?.restorable == false, "a recipe item explains how it comes back")
let ghostSession = CleanSession(date: Date(), origin: "check", outcomes: [ghost], freeBefore: 0, freeAfter: 0)
check(ghostSession.freed == 400_000 && ghostSession.held == 0, "space of a recipe item is freed at once")
do { _ = try vault.restore(ghostItem!, guardWall: env.guardWall); check(false, "a recipe item cannot be restored") } catch { check(true, "") }
_ = try vault.purge([ghostItem!.id])

let packed = Data((0..<200_000).flatMap { "line \($0) of a project file\n".utf8 })
try fm.createDirectory(at: url("Downloads/project"), withIntermediateDirectories: true)
try packed.write(to: url("Downloads/project/notes.txt"))
let packedOutcome = thrifty.remove([RemovalRequest(name: "project", url: url("Downloads/project"), size: Int64(packed.count), mode: .trash, category: "check")])[0]
let packedItem = vault.items().first { $0.name == "project" }
check(packedItem?.kind == .compressed && (packedItem?.spaceUsed ?? .max) < Int64(packed.count) / 2 && !exists("Downloads/project"), "other items are compressed (\(packedItem?.spaceUsed ?? -1) of \(packed.count))")
check(packedOutcome.kept == packedItem?.spaceUsed && CleanSession(date: Date(), origin: "check", outcomes: [packedOutcome], freeBefore: 0, freeAfter: 0).freed > 0, "history counts what compression gave back")
let restoredPack = try vault.restore(packedItem!, guardWall: env.guardWall)
check((try? Data(contentsOf: restoredPack.appendingPathComponent("notes.txt"))) == packed && vault.items().first { $0.name == "project" } == nil, "a compressed item restores byte for byte")

try fm.createDirectory(at: url("Downloads/project"), withIntermediateDirectories: true)
try packed.write(to: url("Downloads/project/notes.txt"))
_ = thrifty.remove([RemovalRequest(name: "project", url: url("Downloads/project"), size: Int64(packed.count), mode: .trash, category: "check")])
let damaged = vault.items().first { $0.name == "project" }!
let archive = base.appendingPathComponent("vault/\(damaged.id.uuidString)/item.aar")
let handle = try FileHandle(forWritingTo: archive); try handle.seekToEnd(); try handle.write(contentsOf: Data([1, 2, 3])); try handle.close()
do { _ = try vault.restore(damaged, guardWall: env.guardWall); check(false, "a damaged archive must not restore") } catch { check(vault.items().contains { $0.id == damaged.id }, "a failed integrity check keeps the item") }
check(((try? vault.purge([damaged.id])) ?? 0) == damaged.spaceUsed, "purging frees what the vault really used")

file("Downloads/photo.jpg", 3_000_000)
_ = thrifty.remove([RemovalRequest(name: "photo.jpg", url: url("Downloads/photo.jpg"), size: 3_000_000, mode: .trash, category: "check")])
check(vault.items().first { $0.name == "photo.jpg" }?.kind == .moved, "files that are already compressed are not recompressed")

// Messages attachments: only sent attachments can be touched, never the database or the numbered parents
file("Library/Messages/Attachments/ab/12/GUID-1/clip.mov", 6_000_000, daysOld: 200)
file("Library/Messages/Attachments/cd/34/GUID-2/new.mov", 6_000_000, daysOld: 3)
file("Library/Messages/chat.db", 1000)
var texting = JunkScanner(env: env)
let sent = texting.scan().first { $0.id == "messages" }?.items ?? []
check(sent.count == 1 && sent[0].url.path.hasSuffix("GUID-1") && !sent[0].selected && sent[0].assessment.verdict == .review, "old large attachments are offered, unticked")
check(env.guardWall.allows(url("Library/Messages/Attachments/ab/12/GUID-1")) && env.guardWall.allows(url("Library/Messages/Attachments/ab/12/GUID-1/clip.mov")), "a sent attachment can be removed")
check(!env.guardWall.allows(url("Library/Messages/chat.db")) && !env.guardWall.allows(url("Library/Messages/Attachments")) && !env.guardWall.allows(url("Library/Messages/Attachments/ab")) && !env.guardWall.allows(url("Library/Messages/Attachments/ab/12")), "the database and numbered parents stay sealed")


// Similar photos: copies of one picture group together, different pictures do not
func picture(seed: UInt64, size: Int, shift: Double = 0) -> CGImage {
    var state = seed
    func next() -> Double { state = state &* 6364136223846793005 &+ 1442695040888963407; return Double((state >> 33) % 1000) / 1000 }
    let w = size, h = size * 3 / 4
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(red: next(), green: next(), blue: next(), alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    for _ in 0..<14 {
        ctx.setFillColor(CGColor(red: next(), green: next(), blue: next(), alpha: 1))
        let r = CGRect(x: next() * Double(w) * 0.8 + shift, y: next() * Double(h) * 0.8, width: next() * Double(w) * 0.4 + 20, height: next() * Double(h) * 0.4 + 20)
        if next() > 0.5 { ctx.fillEllipse(in: r) } else { ctx.fill(r) }
    }
    return ctx.makeImage()!
}
func save(_ image: CGImage, _ rel: String, _ type: UTType, quality: Double = 0.9) {
    let target = url(rel)
    try! fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
    let destination = CGImageDestinationCreateWithURL(target as CFURL, type.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    CGImageDestinationFinalize(destination)
}
save(picture(seed: 1, size: 1600), "Pictures/trip/IMG_1.png", .png)
save(picture(seed: 1, size: 800), "Pictures/trip/IMG_1 small.jpg", .jpeg, quality: 0.6)
save(picture(seed: 1, size: 1600, shift: 25), "Pictures/trip/IMG_1 edit.jpg", .jpeg, quality: 0.8)
save(picture(seed: 2, size: 1600), "Pictures/trip/IMG_2.png", .png)
save(picture(seed: 3, size: 1600), "Desktop/other.png", .png)
let similar = PhotoFinder(env: env, minimumBytes: 0).find()
check(similar.count == 1 && similar[0].photos.count == 3, "three versions of one picture form one group, others stay apart (\(similar.map { $0.photos.count }))")
check(similar.first?.keeper.width == 1600 && similar.first?.extras.contains { $0.url.lastPathComponent == "IMG_1 small.jpg" } == true, "the sharpest copy is the suggested keeper")
var ignoring = env
ignoring.kept = [env.home + "/Pictures/trip/IMG_1 small.jpg"]
check(PhotoFinder(env: ignoring, minimumBytes: 0).find().first?.photos.count == 2, "a kept picture is never offered")

// Duplicates
file("Downloads/a.bin", 1_500_000, daysOld: 5); file("Downloads/a copy.bin", 1_500_000)
var again = JunkScanner(env: env)
let copies = again.scan().first { $0.id == "duplicates" }?.items ?? []
check(copies.count == 1 && copies[0].name == "a copy.bin" && !copies[0].selected, "only the newer copy is offered, unticked")

// Always keep
var choosy = env
choosy.kept = [env.home + "/Library/Caches/com.example.mine"]
file("Library/Caches/com.example.mine/a.cache")
var picky = JunkScanner(env: choosy)
let mine = picky.scan().flatMap(\.items).first { $0.url.path.hasSuffix("com.example.mine") }
check(mine?.assessment.verdict == .keep && mine?.selected == false, "a kept item is never ticked")
let forced = Remover(env: choosy).remove([RemovalRequest(name: "mine", url: url("Library/Caches/com.example.mine"), size: 1, mode: .permanent, category: "check")])[0]
check(forced.status == .skipped && exists("Library/Caches/com.example.mine/a.cache"), "a kept item is never removed")
let parent = Remover(env: choosy).remove([RemovalRequest(name: "parent", url: url("Library/Caches"), size: 1, mode: .trash, category: "check")])[0]
check(parent.status == .skipped && exists("Library/Caches/com.example.mine/a.cache"), "nor with its parent folder")

// Archives and copies
file("Downloads/pack.zip", 6_000_000); file("Downloads/pack/readme.txt", 100)
file("Downloads/old.bin", 25_000_000, daysOld: 400); file("Downloads/old copy.bin", 25_000_000, daysOld: 300)
var later2 = JunkScanner(env: env)
let downloads = later2.scan()
check(downloads.first { $0.id == "archives" }?.items.map(\.name) == ["pack.zip"], "an unpacked archive is offered")
check(!downloads.flatMap(\.items).contains { $0.url.lastPathComponent == "old.bin" }, "the original of a copy is never offered elsewhere")

// Updates
check(Updater.isNewer("v1.2.0", than: "1.1.9") && Updater.isNewer("1.10", than: "1.9") && !Updater.isNewer("1.1.0", than: "1.1"), "versions compare by number")
let key = Curve25519.Signing.PrivateKey()
let payload = Data("release".utf8)
let signature = try key.signature(for: payload).base64EncodedString()
let publicKey = key.publicKey.rawRepresentation.base64EncodedString()
check(Updater.verify(payload, signature: signature, publicKey: publicKey), "a good signature passes")
check(!Updater.verify(Data("tampered".utf8), signature: signature, publicKey: publicKey) && !Updater.verify(payload, signature: signature, publicKey: ""), "bad data or no key fails")

print("\(passed) checks passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
