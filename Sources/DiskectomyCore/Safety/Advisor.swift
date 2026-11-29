import Foundation

/// What the catalogue knows about a location before looking at it.
public struct KnownLocation: Sendable {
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
                       running: [RunningApp]? = nil) -> Assessment {
        if let reason = env.guardWall.blockReason(url) {
            return Assessment(verdict: .keep, reasons: [Reason(.guardWall, reason)], removable: false)
        }
        var result: Assessment
        if let known {
            result = Assessment(verdict: known.verdict, reasons: [Reason(.rule, known.why)], consequence: known.consequence)
        } else {
            result = Assessment(verdict: .review, reasons: [Reason(.rule, "This is not a location Diskectomy knows.")],
                                consequence: "Unknown. Open it in Finder before you decide.")
        }
        let trusted = known?.trusted ?? false
        let profile = ContentProfile.sample(url)

        // Evidence
        let hints = ownerHints.isEmpty ? [url.lastPathComponent] : ownerHints
        if let app = env.runningOwner(of: hints, in: running ?? env.runningApps()) {
            result.escalate(to: .review, Reason(.evidence, "\(app) is open. Quit it before removing this."))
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
        return result
    }
}
