// Signs releases so installed copies can trust them.
//   swift tools/update_key.swift generate        make a key once; prints the public half for Info.plist
//   swift tools/update_key.swift sign <file>     writes <file>.sig
// The private key stays in ~/.diskectomy-update-key. Back it up and never commit it.
import CryptoKit
import Foundation

let keyFile = URL(fileURLWithPath: NSHomeDirectory() + "/.diskectomy-update-key")
let arguments = Array(CommandLine.arguments.dropFirst())
func fail(_ message: String) -> Never { FileHandle.standardError.write(Data((message + "\n").utf8)); exit(1) }

switch arguments.first {
case "generate":
    guard !FileManager.default.fileExists(atPath: keyFile.path) else { fail("A key already exists at \(keyFile.path). It is not overwritten.") }
    let key = Curve25519.Signing.PrivateKey()
    guard FileManager.default.createFile(atPath: keyFile.path, contents: Data(key.rawRepresentation.base64EncodedString().utf8),
                                         attributes: [.posixPermissions: 0o600]) else { fail("Could not write the key.") }
    print("Put this public key in packaging/Info.plist under DKUpdatePublicKey:\n\(key.publicKey.rawRepresentation.base64EncodedString())")
case "sign" where arguments.count == 2:
    guard let text = try? String(contentsOf: keyFile, encoding: .utf8), let raw = Data(base64Encoded: text),
          let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: raw) else { fail("No key. Run: swift tools/update_key.swift generate") }
    guard let data = FileManager.default.contents(atPath: arguments[1]), let signature = try? key.signature(for: data) else { fail("Could not sign \(arguments[1]).") }
    try! Data(signature.base64EncodedString().utf8).write(to: URL(fileURLWithPath: arguments[1] + ".sig"))
    print("Wrote \(arguments[1]).sig")
default:
    fail("Usage: swift tools/update_key.swift generate | sign <file>")
}
