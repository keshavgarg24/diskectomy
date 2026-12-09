import Foundation

struct RGB { let r: Int, g: Int, b: Int }

/// Everything about drawing in a terminal: colour (with fallbacks), width, bars, panels and tables.
enum Term {
    static var forceNoColor = false
    static let isTTY = isatty(STDOUT_FILENO) != 0
    static var color: Bool {
        if forceNoColor || !isTTY { return false }
        let env = ProcessInfo.processInfo.environment
        return env["NO_COLOR"] == nil && env["TERM"] != "dumb"
    }
    static var truecolor: Bool {
        let c = ProcessInfo.processInfo.environment["COLORTERM"] ?? ""
        return c.contains("truecolor") || c.contains("24bit")
    }
    static var unicode: Bool {
        let env = ProcessInfo.processInfo.environment
        let locale = (env["LC_ALL"] ?? env["LC_CTYPE"] ?? env["LANG"] ?? "UTF-8").uppercased()
        return locale.contains("UTF") && env["TERM"] != "linux"
    }
    static var width: Int {
        var w = winsize()
        if ioctl(STDOUT_FILENO, TIOCGWINSZ, &w) == 0, w.ws_col > 0 { return min(110, max(48, Int(w.ws_col))) }
        return 80
    }

    // Diskectomy's own colours.
    static let mint = RGB(r: 120, g: 222, b: 194)
    static let teal = RGB(r: 30, g: 140, b: 124)
    static let orange = RGB(r: 255, g: 138, b: 61)
    static let red = RGB(r: 240, g: 98, b: 98)
    static let gray = RGB(r: 140, g: 160, b: 156)
    static let dim = RGB(r: 80, g: 100, b: 96)
    static let white = RGB(r: 236, g: 246, b: 243)

    private static func code(_ c: RGB, background: Bool = false) -> String {
        if truecolor { return "\(background ? 48 : 38);2;\(c.r);\(c.g);\(c.b)" }
        func level(_ v: Int) -> Int { v < 48 ? 0 : v < 115 ? 1 : (v - 35) / 40 }
        return "\(background ? 48 : 38);5;\(16 + 36 * level(c.r) + 6 * level(c.g) + level(c.b))"
    }

    static func paint(_ s: String, _ c: RGB? = nil, bold: Bool = false, dim: Bool = false, italic: Bool = false) -> String {
        guard color else { return s }
        var parts: [String] = []
        if bold { parts.append("1") }
        if dim { parts.append("2") }
        if italic { parts.append("3") }
        if let c { parts.append(code(c)) }
        return parts.isEmpty ? s : "\u{1B}[\(parts.joined(separator: ";"))m\(s)\u{1B}[0m"
    }

    /// A coloured chip such as " SAFE ": dark text on a colour.
    static func chip(_ s: String, _ c: RGB) -> String {
        guard color else { return "[\(s)]" }
        let ink = truecolor ? "38;2;10;31;28" : "38;5;16"
        return "\u{1B}[\(code(c, background: true));\(ink);1m \(s) \u{1B}[0m"
    }

    /// Control characters in a file name, a path or model text could move the cursor or recolour the terminal,
    /// so anything not typed by this program is shown with a visible placeholder instead.
    static func safe(_ s: String) -> String {
        guard s.unicodeScalars.contains(where: { $0.value < 0x20 || $0.value == 0x7F || ($0.value >= 0x80 && $0.value < 0xA0) }) else { return s }
        return String(String.UnicodeScalarView(s.unicodeScalars.map { $0.value < 0x20 || $0.value == 0x7F || ($0.value >= 0x80 && $0.value < 0xA0) ? "\u{FFFD}" : $0 }))
    }

    static func visibleLength(_ s: String) -> Int {
        var n = 0, inEscape = false
        for ch in s {
            if inEscape { if ch.isLetter { inEscape = false } }
            else if ch == "\u{1B}" { inEscape = true }
            else { n += 1 }
        }
        return n
    }

    static func pad(_ s: String, _ width: Int, right: Bool = false) -> String {
        let gap = max(0, width - visibleLength(s))
        return right ? String(repeating: " ", count: gap) + s : s + String(repeating: " ", count: gap)
    }

    /// Cuts a styled string to `width` visible characters without cutting through a colour code.
    static func truncateVisible(_ s: String, _ width: Int) -> String {
        guard visibleLength(s) > width else { return s }
        var out = "", seen = 0, inEscape = false
        for ch in s {
            if inEscape { out.append(ch); if ch.isLetter { inEscape = false }; continue }
            if ch == "\u{1B}" { out.append(ch); inEscape = true; continue }
            if seen >= width { break }
            out.append(ch); seen += 1
        }
        return out + (color ? "\u{1B}[0m" : "")
    }

    static func clip(_ s: String, _ width: Int) -> String {
        let s = safe(s)
        guard s.count > width, width > 1 else { return s }
        return String(s.prefix(width - 1)) + "…"
    }

    static func middleClip(_ s: String, _ width: Int) -> String {
        let s = safe(s)
        guard s.count > width, width > 3 else { return s }
        let head = (width - 1) / 2, tail = width - 1 - head
        return String(s.prefix(head)) + "…" + String(s.suffix(tail))
    }

    private static let eighths = ["", "▏", "▎", "▍", "▌", "▋", "▊", "▉"]

    /// A horizontal bar. `fraction` 0...1.
    static func bar(_ fraction: Double, width: Int, fill: RGB = mint, empty: RGB = dim) -> String {
        let f = max(0, min(1, fraction))
        if !unicode {
            let n = Int((f * Double(width)).rounded())
            return paint(String(repeating: "#", count: n), fill) + paint(String(repeating: ".", count: width - n), empty)
        }
        let total = f * Double(width)
        let full = Int(total), part = Int((total - Double(full)) * 8)
        let used = full + (part > 0 ? 1 : 0)
        return paint(String(repeating: "█", count: full) + eighths[part], fill) + paint(String(repeating: "▁", count: max(0, width - used)), empty)
    }

    /// A bar made of several coloured parts that add up to at most 1.
    static func stacked(_ parts: [(Double, RGB)], width: Int) -> String {
        var out = "", used = 0
        for (f, c) in parts {
            let n = max(0, min(width - used, Int((f * Double(width)).rounded())))
            out += paint(String(repeating: unicode ? "█" : "#", count: n), c); used += n
        }
        return out + paint(String(repeating: unicode ? "▁" : ".", count: width - used), dim)
    }

    static func sparkline(_ values: [Double]) -> String {
        guard let hi = values.max(), hi > 0 else { return String(repeating: "▁", count: values.count) }
        let glyphs = Array("▁▂▃▄▅▆▇█")
        return paint(String(values.map { glyphs[min(7, Int($0 / hi * 7.999))] }), mint)
    }

    /// A rounded box. Lines longer than the box are clipped, never wrapped.
    static func panel(_ title: String?, _ lines: [String], width: Int = Term.width) -> String {
        let inner = width - 4
        let tl = unicode ? "╭" : "+", tr = unicode ? "╮" : "+", bl = unicode ? "╰" : "+", br = unicode ? "╯" : "+"
        let h = unicode ? "─" : "-", v = unicode ? "│" : "|"
        var top = tl + h
        if let title {
            let t = " \(title) "
            top += paint(t, mint, bold: true) + String(repeating: h, count: max(0, width - 3 - visibleLength(t)))
        } else { top += String(repeating: h, count: width - 3) }
        top += tr
        var out = [paint(top, dim)]
        for line in lines {
            let l = truncateVisible(line, inner)
            out.append(paint(v, dim) + " " + pad(l, inner) + " " + paint(v, dim))
        }
        out.append(paint(bl + String(repeating: h, count: width - 2) + br, dim))
        return out.joined(separator: "\n")
    }

    static func rule(_ title: String? = nil, width: Int = Term.width) -> String {
        let h = unicode ? "─" : "-"
        guard let title else { return paint(String(repeating: h, count: width), dim) }
        let t = " \(title) "
        return paint("\(h)\(h)", dim) + paint(t, mint, bold: true) + paint(String(repeating: h, count: max(0, width - 2 - visibleLength(t))), dim)
    }

    static func heading(_ s: String) -> String { "\n" + paint(s.uppercased(), gray, bold: true) }
}

/// A line that updates in place while work runs. Silent when output is not a terminal.
final class Spinner: @unchecked Sendable {
    private var label: String
    private let lock = NSLock()
    private var running = false
    private let frames = Term.unicode ? Array("⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏").map(String.init) : ["|", "/", "-", "\\"]

    init(_ label: String) { self.label = label }

    func update(_ text: String) { lock.lock(); label = text; lock.unlock() }

    func start() {
        guard isatty(STDERR_FILENO) != 0 else { return }
        running = true
        Thread.detachNewThread { [self] in
            var i = 0
            while true {
                lock.lock(); let on = running, text = label; lock.unlock()
                if !on { break }
                let line = "\r\u{1B}[2K" + Term.paint(frames[i % frames.count], Term.mint) + " " + Term.clip(text, Term.width - 4)
                FileHandle.standardError.write(Data(line.utf8))
                i += 1
                usleep(90_000)
            }
        }
    }

    func stop(_ final: String? = nil) {
        lock.lock(); let wasRunning = running; running = false; lock.unlock()
        guard wasRunning else { return }
        usleep(120_000)
        FileHandle.standardError.write(Data("\r\u{1B}[2K".utf8))
        if let final { FileHandle.standardError.write(Data((final + "\n").utf8)) }
    }
}

extension Term {
    /// The last line of defence for everything printed. Only line breaks, tabs and well-formed colour codes
    /// (ESC [ digits ; m) pass through. Any other control character, including cursor moves and the
    /// sequences that set a window title, is replaced, wherever the text came from.
    static func sanitized(_ s: String) -> String {
        let scalars = Array(s.unicodeScalars)
        var out = String.UnicodeScalarView()
        var i = 0
        while i < scalars.count {
            let u = scalars[i]
            if u == "\u{1B}" {
                var j = i + 1
                if j < scalars.count, scalars[j] == "[" {
                    j += 1
                    while j < scalars.count, scalars[j] == ";" || ("0"..."9").contains(scalars[j]) { j += 1 }
                    if j < scalars.count, scalars[j] == "m" { out.append(contentsOf: scalars[i...j]); i = j + 1; continue }
                }
                out.append("\u{FFFD}")
            } else if u == "\n" || u == "\t" || (u.value >= 0x20 && u.value != 0x7F && !(u.value >= 0x80 && u.value < 0xA0)) {
                out.append(u)
            } else { out.append("\u{FFFD}") }
            i += 1
        }
        return String(out)
    }
}

func out(_ s: String = "") { print(Term.sanitized(s)) }
func err(_ s: String) { FileHandle.standardError.write(Data((Term.sanitized(s) + "\n").utf8)) }

func fail(_ message: String, hint: String? = nil) -> Never {
    err(Term.paint("✗ ", Term.red, bold: true) + message)
    if let hint { err(Term.paint("  " + hint, Term.gray)) }
    exit(1)
}
