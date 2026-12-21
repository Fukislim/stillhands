import AppKit

let args = CommandLine.arguments
if let i = args.firstIndex(of: "--render-docs") {
    let dir = args.indices.contains(i + 1) ? args[i + 1] : "docs/images"
    DocsRenderer.run(outputDir: URL(fileURLWithPath: dir))
    exit(0)
}
if let i = args.firstIndex(of: "--install-face-model") {
    FaceTools.installModel(from: args.indices.contains(i + 1) ? args[i + 1] : nil)
}
if let i = args.firstIndex(of: "--face-eval"), args.indices.contains(i + 2) {
    FaceTools.evaluate(lfw: args[i + 1], pairsFile: args[i + 2])
}
if let i = args.firstIndex(of: "--face-blink-test") {
    FaceTools.blinkTest(seconds: args.indices.contains(i + 1) ? TimeInterval(args[i + 1]) ?? 30 : 30)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
