import CryptoKit
import Foundation

public struct AvailableUpdate: Hashable, Sendable {
    public let version: String
    public let notes: String
    public let page: URL
    public let zip: URL?
    public let signature: URL?
}

/// Looks for a newer release on GitHub. Nothing about this Mac is sent: it is a plain download of a public page.
public enum Updater {
    public static let releases = URL(string: "https://api.github.com/repos/keshavgarg24/diskectomy/releases/latest")!

    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        func parts(_ s: String) -> [Int] {
            s.drop { $0 == "v" || $0 == "V" }.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
        }
        let a = parts(candidate), b = parts(current)
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    private struct Release: Decodable {
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        let tag_name: String
        let body: String?
        let html_url: URL
        let assets: [Asset]
    }

    public static func parse(_ data: Data, current: String) -> AvailableUpdate? {
        guard let release = try? JSONDecoder().decode(Release.self, from: data), isNewer(release.tag_name, than: current),
              release.html_url.scheme == "https" else { return nil }
        let zip = release.assets.first { $0.name.hasSuffix("-universal.zip") }
        let signature = zip.flatMap { z in release.assets.first { $0.name == z.name + ".sig" } }
        return AvailableUpdate(version: String(release.tag_name.drop { $0 == "v" }), notes: release.body ?? "", page: release.html_url,
                               zip: zip?.browser_download_url, signature: signature?.browser_download_url)
    }

    public static func check(current: String) async throws -> AvailableUpdate? {
        var request = URLRequest(url: releases, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 404 { return nil }   // no release published yet
        guard status == 200 else { throw URLError(.badServerResponse) }
        return parse(data, current: current)
    }

    /// True only when `signature` (base64 Ed25519) was made over `data` by the holder of the private key.
    public static func verify(_ data: Data, signature: String, publicKey: String) -> Bool {
        guard let keyBytes = Data(base64Encoded: publicKey), let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyBytes),
              let sig = Data(base64Encoded: signature.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
        return key.isValidSignature(sig, for: data)
    }

    public enum Failure: LocalizedError {
        case unsigned, badSignature, wrongContents, cannotReplace
        public var errorDescription: String? {
            switch self {
            case .unsigned: "This update cannot be installed automatically. Download it from the release page."
            case .badSignature: "The download did not pass its signature check, so it was not installed."
            case .wrongContents: "The download does not contain the expected app, so it was not installed."
            case .cannotReplace: "Diskectomy cannot replace itself here. Move it to Applications, or download the update by hand."
            }
        }
    }

    /// Downloads, checks the signature and swaps the app bundle. The caller relaunches afterwards.
    public static func install(_ update: AvailableUpdate, over app: URL, bundleID: String, publicKey: String) async throws {
        guard !publicKey.isEmpty, let zip = update.zip, let signatureURL = update.signature,
              zip.scheme == "https", signatureURL.scheme == "https" else { throw Failure.unsigned }
        let fm = FileManager.default
        // A translocated or read-only copy cannot be swapped.
        guard app.pathExtension == "app", !app.path.contains("/AppTranslocation/"),
              fm.isWritableFile(atPath: app.deletingLastPathComponent().path) else { throw Failure.cannotReplace }
        let (data, _) = try await URLSession.shared.data(from: zip)
        let (signature, _) = try await URLSession.shared.data(from: signatureURL)
        guard verify(data, signature: String(decoding: signature, as: UTF8.self), publicKey: publicKey) else { throw Failure.badSignature }

        let work = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? fm.removeItem(at: work) }
        let archive = work.appendingPathComponent("update.zip"), unpacked = work.appendingPathComponent("unpacked")
        try data.write(to: archive)
        let fresh = unpacked.appendingPathComponent("Diskectomy.app")
        guard Shell.run("/usr/bin/ditto", ["-x", "-k", archive.path, unpacked.path]).status == 0,
              let info = NSDictionary(contentsOf: fresh.appendingPathComponent("Contents/Info.plist")),
              info["CFBundleIdentifier"] as? String == bundleID,
              // A signed but older release must not be able to take the app backwards.
              (info["CFBundleShortVersionString"] as? String) == update.version,
              Shell.run("/usr/bin/codesign", ["--verify", "--strict", fresh.path]).status == 0 else { throw Failure.wrongContents }
        _ = try fm.replaceItemAt(app, withItemAt: fresh)
    }
}
