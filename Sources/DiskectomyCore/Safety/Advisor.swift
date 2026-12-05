import Foundation

/// What the catalogue knows about a location before looking at it.
public struct KnownLocation: Hashable, Sendable {
    public var verdict: Verdict
    public var why: String
    public var consequence: String
    /// A well-understood, rebuildable store. Source files, repositories or documents inside it
    /// are normal, so those checks and the model are not allowed to second-guess it.
    public var trusted: Bool

    public init(_ verdict: Verdict, _ why: String, consequence: String, trusted: Bool = false) {
        self.verdict = verdict; self.why = why; self.consequence = consequence; self.trusted = trusted
    }
}

/// The hybrid advisor. Four layers, applied in order:
///
///   1. Protection wall  (PathGuard)     may this be removed at all?
///   2. Known locations  (catalogue)     what is this folder, and does it grow back?
///   3. Evidence         (live checks)   is its app open, are there logins, projects or documents inside?
///   4. Tiny model       (JunkModel)     does it look like disposable data or like something you made?
///
/// One rule ties them together: layers 3 and 4 can only make a verdict more cautious, never less.
/// So neither a wrong guess by the model nor an odd folder can turn something into "Safe to remove".
public struct Advisor: Sendable {
    public static let looksDisposable = 0.80
    public static let looksValuable = 0.20
    public static let doubtfulForCatalogue = 0.15

    public let env: ScanEnvironment
    public init(env: ScanEnvironment) { self.env = env }

    public func assess(_ url: URL, known: KnownLocation?, ownerHints: [String] = [], modified: Date? = nil,
                       running: [RunningApp]? = nil, processes: [String]? = nil) -> Assessment {
        if let reason = env.guardWall.blockReason(url) {
            var blocked = Assessment(verdict: .keep, reasons: [Reason(.guardWall, reason)], removable: false)
            blocked.confidence = .high
            return blocked
        }
        var result: Assessment
        if let known {
            result = Assessment(verdict: known.verdict, reasons: [Reason(.rule, known.why)], consequence: known.consequence)
        } else {
            result = Assessment(verdict: .review, reasons: [Reason(.rule, "This is not a location Diskectomy knows.")],
                                consequence: "Unknown. Open it in Finder before you decide.")
        }
        let trusted = known?.trusted ?? false
        // Deep enough that a login file or project buried a few levels down is still seen.
        let profile = ContentProfile.sample(url, limit: 8000, maxDepth: 8)

        // Evidence
        let hints = ownerHints.isEmpty ? [url.lastPathComponent] : ownerHints
        if let app = env.runningOwner(of: hints, in: running ?? env.runningApps()) {
            result.escalate(to: .review, Reason(.evidence, "\(app) is open. Quit it before removing this."))
        }
        if let tool = env.runningTool(for: url.path, processes: { processes ?? env.runningProcesses() }) {
            result.escalate(to: .review, Reason(.evidence, "\(tool) is running and may be using this. Let it finish first."))
        }
        if profile.hasVirtualDisk, !trusted {
            result.escalate(to: .review, Reason(.evidence, "Contains a virtual machine or container disk, which can hold a whole system of files."))
        }
        if let secret = profile.secretNames.first {
            result.escalate(to: known == nil ? .keep : .review,
                            Reason(.evidence, "Contains “\(secret)”, a name often used for logins or keys."))
        }
        if !trusted {
            if profile.hasGitRepository {
                result.escalate(to: .review, Reason(.evidence, "Contains a Git repository, which may hold work that exists nowhere else."))
            }
            if profile.sampled >= 3, profile.share(profile.documents + profile.media) > 0.4 {
                result.escalate(to: .review, Reason(.evidence, "Much of it is documents, photos, audio or video."))
            }
        }

        // The user's own choice outranks every guess. It only ever adds caution.
        if env.isKept(url.path) {
            result.escalate(to: .keep, Reason(.evidence, "You chose to always keep this."))
        } else if env.holdsKept(url.path) {
            result.escalate(to: .keep, Reason(.evidence, "It holds something you chose to always keep."))
        }

        // Model
        let ageDays = modified.map { env.now.timeIntervalSince($0) / 86_400 }
        let score = JunkModel.score(Features.vector(relativePath: env.relative(url.path), profile: profile, ageDays: ageDays))
        result.junkScore = score
        let percent = Int((score * 100).rounded())
        if known == nil {
            if score <= Self.looksValuable {
                result.escalate(to: .keep, Reason(.model, "Looks like data you or an app created (\(percent)% disposable)."))
            } else if score >= Self.looksDisposable {
                result.reasons.append(Reason(.model, "Looks disposable (\(percent)%), but a guess is never selected for you."))
            } else {
                result.reasons.append(Reason(.model, "The model is unsure (\(percent)% disposable)."))
            }
        } else if !trusted, score < Self.doubtfulForCatalogue {
            result.escalate(to: .review, Reason(.model, "Its contents look unlike ordinary junk (\(percent)% disposable)."))
        }
        if let modified, env.now.timeIntervalSince(modified) < 3_600 {
            result.reasons.append(Reason(.evidence, "Something wrote to it within the last hour."))
        }
        if profile.truncated {
            result.reasons.append(Reason(.evidence, "It is very large, so only part of it was checked."))
        }

        if known == nil { result.confidence = .low }
        else if result.verdict == known?.verdict, !profile.truncated, score >= Self.looksValuable || trusted { result.confidence = .high }
        return result
    }
}
