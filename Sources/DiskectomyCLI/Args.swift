import Foundation

struct Args {
    var positional: [String] = []
    var flags: [String: String] = [:]

    /// Flags that take a value. Everything else starting with a dash is on or off.
    static let valued: Set<String> = ["n", "limit", "min", "depth", "days", "category", "older", "policy", "items", "path"]

    init(_ raw: [String]) {
        var i = 0
        while i < raw.count {
            let token = raw[i]
            if token.hasPrefix("--"), token.count > 2 {
                let body = String(token.dropFirst(2))
                if let eq = body.firstIndex(of: "=") { flags[String(body[..<eq])] = String(body[body.index(after: eq)...]) }
                else if Args.valued.contains(body), i + 1 < raw.count { flags[body] = raw[i + 1]; i += 1 }
                else { flags[body] = "" }
            } else if token.hasPrefix("-"), token.count == 2, token != "--" {
                let name = String(token.dropFirst())
                if Args.valued.contains(name), i + 1 < raw.count { flags[name] = raw[i + 1]; i += 1 } else { flags[name] = "" }
            } else { positional.append(token) }
            i += 1
        }
    }

    func has(_ names: String...) -> Bool { names.contains { flags[$0] != nil } }
    func value(_ names: String...) -> String? { names.compactMap { flags[$0] }.first { !$0.isEmpty } }
    func int(_ names: String..., default d: Int) -> Int { names.compactMap { flags[$0] }.compactMap { Int($0) }.first ?? d }
}

/// "100MB", "1.5 GB", "500m" and plain bytes.
func parseSize(_ text: String) -> Int64? {
    let t = text.trimmingCharacters(in: .whitespaces).lowercased()
    let units: [(String, Double)] = [("tb", 1e12), ("gb", 1e9), ("mb", 1e6), ("kb", 1e3), ("t", 1e12), ("g", 1e9), ("m", 1e6), ("k", 1e3), ("b", 1)]
    for (suffix, factor) in units where t.hasSuffix(suffix) {
        if let n = Double(t.dropLast(suffix.count).trimmingCharacters(in: .whitespaces)) { return Int64(n * factor) }
    }
    return Int64(t)
}

func absolute(_ path: String) -> String {
    let expanded = (path as NSString).expandingTildeInPath
    return URL(fileURLWithPath: expanded, relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath)).standardizedFileURL.path
}

func wrap(_ text: String, width: Int) -> [String] {
    var lines: [String] = [], line = ""
    for word in Term.safe(text).split(separator: " ", omittingEmptySubsequences: true) {
        if line.isEmpty { line = String(word) }
        else if line.count + 1 + word.count <= width { line += " " + word }
        else { lines.append(line); line = String(word) }
    }
    if !line.isEmpty { lines.append(line) }
    return lines.isEmpty ? [""] : lines
}
