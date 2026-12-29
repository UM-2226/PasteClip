import AppKit
import Foundation

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var pasteController: PasteController!
    private var copyClipController: CopyClipController!

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        pasteController = PasteController()
        copyClipController = CopyClipController()

        ClipboardMonitor.shared.addListener { [weak self] observation in
            self?.pasteController.handleObservation(observation)
            self?.copyClipController.handleObservation(observation)
        }
        ClipboardMonitor.shared.start()
    }

    public func applicationWillTerminate(_ notification: Notification) {
        ClipboardMonitor.shared.stop()
    }
}
