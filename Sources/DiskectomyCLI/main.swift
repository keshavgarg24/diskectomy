import DiskectomyCore
import Foundation

let raw = Array(CommandLine.arguments.dropFirst())
var args = Args(raw)
if args.has("no-color") { Term.forceNoColor = true }
let command = args.has("version") ? "version" : args.positional.first.map { $0.lowercased() } ?? "help"
args.positional = Array(args.positional.dropFirst())

func help() {
    header()
    out()
    let rows: [(String, [(String, String)])] = [
        ("Look", [("status", "Disk usage, recovery and permissions at a glance"),
                  ("scan [path]", "Where the space is, with bars. Defaults to your home folder"),
                  ("tree [path]", "A size tree. --depth 3 goes deeper"),
                  ("top [path]", "The largest files. --min 500MB, -n 20"),
                  ("apps", "Installed apps by size"),
                  ("watch", "Live free space with a trend line")]),
        ("Decide", [("junk", "Everything that could go, each with a verdict. --all lists items"),
                    ("explain <path>", "What a file or folder is, and whether to remove it"),
                    ("photos", "Pictures that look alike"),
                    ("ask \"...\"", "Ask the on-device assistant about the last check")]),
        ("Act", [("clean", "Remove what is safe. --dry-run shows it first, --yes skips the question"),
                 ("recover list|restore|purge", "Bring removed items back, or delete them for good"),
                 ("keep add|remove|list", "Paths Diskectomy must never suggest")]),
        ("Other", [("history", "What was removed and when. --csv exports"),
                   ("snapshots", "Local Time Machine snapshots"),
                   ("doctor", "Check permissions and setup"),
                   ("completions zsh|bash|fish", "Shell completion script")]),
    ]
    for (title, items) in rows {
        out(Term.paint(title.uppercased(), Term.gray, bold: true))
        for (name, text) in items {
            for (n, line) in wrap(text, width: max(24, Term.width - 32)).enumerated() {
                out("  " + (n == 0 ? Term.paint(Term.pad(name, 28), Term.mint) : String(repeating: " ", count: 28)) + line)
            }
        }
        out()
    }
    out(Term.paint("FLAGS", Term.gray, bold: true))
    out("  " + Term.paint(Term.pad("--json", 28), Term.mint) + "Machine-readable output, for scripts")
    out("  " + Term.paint(Term.pad("--no-color", 28), Term.mint) + "Plain text. NO_COLOR is respected too")
    out()
    for line in wrap("Only “Safe to remove” items are ever selected. Protected folders (keys, iCloud, Mail, Messages) can never be removed.", width: Term.width - 2) { out(Term.paint(line, Term.gray)) }
}

func completions(_ shell: String) {
    let commands = "status scan tree top apps watch junk explain photos ask clean recover keep history snapshots doctor completions help version"
    switch shell {
    case "zsh":
        print("#compdef diskectomy\n_arguments '1:command:(\(commands))' '*:path:_files'")
    case "bash":
        print("_diskectomy() { COMPREPLY=( $(compgen -W \"\(commands)\" -- \"${COMP_WORDS[COMP_CWORD]}\") ); }\ncomplete -o default -F _diskectomy diskectomy")
    case "fish":
        for c in commands.split(separator: " ") { print("complete -c diskectomy -n __fish_use_subcommand -a \(c)") }
    default: fail("Use zsh, bash or fish.")
    }
}

switch command {
case "status": cmdStatus(args)
case "scan": cmdScan(args)
case "tree": cmdTree(args)
case "top": cmdTop(args)
case "apps": cmdApps(args)
case "watch": cmdWatch(args)
case "junk", "check", "analyze": cmdJunk(args)
case "explain": cmdExplain(args)
case "photos": cmdPhotos(args)
case "ask": cmdAsk(args)
case "clean": cmdClean(args)
case "recover", "recovery": cmdRecover(args)
case "keep": cmdKeep(args)
case "history": cmdHistory(args)
case "snapshots": cmdSnapshots(args)
case "doctor": cmdDoctor(args)
case "completions": completions(args.positional.first ?? "zsh")
case "version", "--version": out("diskectomy \(AppInfo.version)")
case "help", "-h", "--help": help()
default: fail("Unknown command “\(command)”.", hint: "Run diskectomy help to see what it can do.")
}
