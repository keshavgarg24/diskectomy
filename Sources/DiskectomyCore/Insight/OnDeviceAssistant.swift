import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device language model, used only to explain things in words and to answer questions about what
/// a check found. Its text is shown to the user and is never used to decide or to remove anything.
/// Nothing leaves this Mac. It needs macOS 26 with Apple Intelligence turned on.
public enum OnDeviceAssistant {
    public static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) { return SystemLanguageModel.default.availability == .available }
        #endif
        return false
    }

    /// Why it is or is not available, in words. Nil when the OS has no on-device model at all.
    public static var availabilityNote: String? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return "ready, runs on this Mac"
            case .unavailable(.appleIntelligenceNotEnabled): return "turn on Apple Intelligence in System Settings to use it"
            case .unavailable(.deviceNotEligible): return "this Mac does not support Apple Intelligence"
            case .unavailable(.modelNotReady): return "the model is still downloading"
            case .unavailable: return "not available right now"
            }
        }
        #endif
        return "needs macOS 26 or newer"
    }

    private static let rules = """
    You are the assistant inside Diskectomy, a Mac cleaner. Answer in plain English, in at most four short sentences, \
    using only the facts you are given. Only call something safe to remove if the facts say "Safe to remove". \
    Never invent file names, sizes or numbers. If the facts do not answer the question, say so. \
    Never tell the user to run commands that delete files.
    """

    /// Answers a question about the facts of the last check.
    public static func answer(_ question: String, facts: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession(instructions: rules)
            let response = try await session.respond(to: "Facts about this Mac:\n\(facts)\n\nQuestion: \(question)")
            return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        #endif
        throw Failure.unavailable
    }

    /// Two plain sentences about a folder the built-in guide does not recognise.
    public static func describe(_ item: JunkItem) async -> String? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), isAvailable {
            var lines = ["Path: \(item.url.path)", "Size: \(Format.bytes(item.size))"]
            if let f = item.facts {
                if let app = f.ownerApp { lines.append("Belongs to app: \(app)") }
                lines.append("Files: \(f.measure.fileCount)")
                if !f.measure.kinds.isEmpty { lines.append("Made of: " + f.measure.kinds.prefix(3).map { "\($0.0) \(Format.bytes($0.1))" }.joined(separator: ", ")) }
                if !f.measure.largestFiles.isEmpty { lines.append("Largest files: " + f.measure.largestFiles.prefix(3).joined(separator: ", ")) }
            }
            let session = LanguageModelSession(instructions: "You explain what a file or folder on a Mac probably is. Reply with two short plain sentences. Say \"probably\" when unsure. Do not advise deleting it.")
            return (try? await session.respond(to: lines.joined(separator: "\n")))?.content.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        #endif
        return nil
    }

    public enum Failure: LocalizedError {
        case unavailable
        public var errorDescription: String? { availabilityNote.map { "The on-device assistant is not available: \($0)." } ?? "The on-device assistant is not available." }
    }

    /// The facts handed to the assistant: a compact, honest summary of a check. Paths are shortened with ~.
    public static func facts(volume: VolumeInfo, categories: [JunkCategory], held: [HeldItem], kept: Int) -> String {
        var lines = ["Disk: \(Format.bytes(volume.used)) used of \(Format.bytes(volume.total)), \(Format.bytes(volume.available)) free, \(Format.bytes(volume.purgeable)) purgeable."]
        let all = categories.flatMap(\.items)
        for v in Verdict.allCases {
            let items = all.filter { $0.assessment.verdict == v }
            lines.append("\(v.title): \(Format.bytes(items.reduce(0) { $0 + $1.size })) in \(items.count) items.")
        }
        lines.append("Categories (size, safe part):")
        for c in categories.prefix(12) { lines.append("- \(c.name): \(Format.bytes(c.size)), safe \(Format.bytes(c.size(of: .remove)))") }
        lines.append("Biggest items (size, verdict, why):")
        for i in all.sorted(by: { $0.size > $1.size }).prefix(15) {
            lines.append("- \((i.url.path as NSString).abbreviatingWithTildeInPath): \(Format.bytes(i.size)), \(i.assessment.verdict.title), \(i.assessment.headline)")
        }
        lines.append("Recovery holds \(held.count) items using \(Format.bytes(held.reduce(0) { $0 + $1.spaceUsed })). The user keeps \(kept) paths on the always-keep list.")
        return lines.joined(separator: "\n")
    }
}
