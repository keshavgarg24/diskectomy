import Foundation

/// Turns a path and its profile into the numbers the model reads.
/// The order here must match FEATURES in tools/train_model.py; the checks verify it.
public enum Features {
    static let nameWords: [(String, [String])] = [
        ("name_cache", ["cache"]), ("name_log", ["log"]), ("name_temp", ["tmp", "temp"]),
        ("name_build", ["build", "dist", "derived", "intermediates"]),
        ("name_backup", ["backup", "archive"]), ("name_userdata", ["document", "project", "photo", "library", "vault", "notes"]),
        ("name_appdata", ["profile", "storage", "database", "data", "support"]),
        ("name_settings", ["config", "preference", "settings"]),
    ]
    static let regenerableNames: Set<String> = ["node_modules", "__pycache__", "deriveddata", ".next", ".turbo", "target", ".gradle", ".pytest_cache", ".mypy_cache", "gpucache", "code cache", "shadercache", "cacheddata"]

    /// Names the shipped weights were trained with.
    public static var trainedNames: [String] { ModelWeights.featureNames }

    public static let names: [String] = nameWords.map(\.0) + [
        "regenerable_name", "in_caches", "in_logs", "in_downloads", "in_documents", "in_app_support", "hidden",
        "share_cache", "share_documents", "share_media", "share_source", "share_database", "share_installer",
        "has_secret", "has_git", "has_cache_tag", "age_old", "age_recent",
    ]

    public static func vector(relativePath: String, profile: ContentProfile, ageDays: Double?) -> [Double] {
        let rel = relativePath.lowercased()
        let parts = rel.split(separator: "/").map(String.init)
        let leaf = parts.last ?? rel
        var v = nameWords.map { entry in entry.1.contains { leaf.contains($0) } ? 1.0 : 0.0 }
        func flag(_ b: Bool) { v.append(b ? 1 : 0) }
        flag(regenerableNames.contains(leaf))
        flag(parts.dropLast().contains("caches") || parts.dropLast().contains(".cache"))
        flag(parts.dropLast().contains("logs"))
        flag(parts.first == "downloads")
        flag(parts.first == "documents" || parts.first == "desktop" || parts.first == "pictures")
        flag(rel.hasPrefix("library/application support/"))
        flag(leaf.hasPrefix("."))
        v += [profile.share(profile.cacheLike), profile.share(profile.documents), profile.share(profile.media),
              profile.share(profile.source), profile.share(profile.databases), profile.share(profile.installers)]
        flag(!profile.secretNames.isEmpty)
        flag(profile.hasGitRepository)
        flag(profile.hasCacheTag)
        flag((ageDays ?? 0) > 90)
        flag(ageDays.map { $0 < 7 } ?? false)
        return v
    }
}

/// A logistic regression: one weight per feature. It is about 30 numbers, runs in microseconds,
/// needs no network and no framework, and every contribution can be explained.
public enum JunkModel {
    public static func score(_ features: [Double]) -> Double {
        precondition(features.count == ModelWeights.weights.count, "feature list and weights differ")
        let z = zip(features, ModelWeights.weights).reduce(ModelWeights.bias) { $0 + $1.0 * $1.1 }
        return 1 / (1 + exp(-z))
    }
}
