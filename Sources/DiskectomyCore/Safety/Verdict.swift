import Foundation

/// The three answers the advisor can give. Ordering matters: a higher value is more cautious,
/// and when two layers disagree the more cautious one wins.
public enum Verdict: Int, Codable, Comparable, Sendable, CaseIterable {
    case remove = 0, review = 1, keep = 2
    public static func < (a: Verdict, b: Verdict) -> Bool { a.rawValue < b.rawValue }

    public var title: String {
        switch self {
        case .remove: "Safe to remove"
        case .review: "Check first"
        case .keep: "Keep"
        }
    }
}

public struct Reason: Hashable, Codable, Sendable {
    public enum Layer: String, Codable, Sendable { case guardWall = "Protection", rule = "Known location", evidence = "Evidence", model = "Model" }
    public let layer: Layer
    public let text: String
    public init(_ layer: Layer, _ text: String) { self.layer = layer; self.text = text }
}

/// How sure the advisor is about its verdict.
public enum Confidence: Int, Codable, Sendable {
    case low, medium, high
    public var title: String { self == .high ? "High confidence" : self == .medium ? "Medium confidence" : "Low confidence" }
}

public struct Assessment: Hashable, Codable, Sendable {
    public var verdict: Verdict
    public var confidence: Confidence = .medium
    public var reasons: [Reason]
    /// What the user will notice after removing it.
    public var consequence: String
    /// The model's estimate that the content is disposable, 0...1. Nil when the model was not consulted.
    public var junkScore: Double?
    /// False only for protected items: they cannot be selected at all.
    public var removable: Bool

    public init(verdict: Verdict, reasons: [Reason], consequence: String = "", junkScore: Double? = nil, removable: Bool = true) {
        self.verdict = verdict; self.reasons = reasons; self.consequence = consequence
        self.junkScore = junkScore; self.removable = removable
    }

    public var headline: String { reasons.first?.text ?? verdict.title }

    mutating func escalate(to v: Verdict, _ reason: Reason) {
        if v > verdict { verdict = v; reasons.insert(reason, at: 0) } else { reasons.append(reason) }
    }
}
