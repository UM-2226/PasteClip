import AppKit

if CommandLine.arguments.contains("--self-test") {
    let code = PasteClipSelfTest.runAll()
    exit(code)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
