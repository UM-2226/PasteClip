import AppKit
import ApplicationServices
import AVFoundation
import Carbon
import Foundation

@MainActor
public final class PasteHelper {
    public static let shared = PasteHelper()
    private var copyPlayer: AVAudioPlayer?
    private var pastePlayer: AVAudioPlayer?

    private init() {
        loadSounds()
    }

    private func loadSounds() {
        let resourceURL = Bundle.main.resourceURL
        if let copyURL = resourceURL?.appendingPathComponent("Copy.aiff"),
           FileManager.default.fileExists(atPath: copyURL.path) {
            copyPlayer = try? AVAudioPlayer(contentsOf: copyURL)
        }
        if let pasteURL = resourceURL?.appendingPathComponent("Paste.aiff"),
           FileManager.default.fileExists(atPath: pasteURL.path) {
            pastePlayer = try? AVAudioPlayer(contentsOf: pasteURL)
        }
    }

    public func playCopySound(enabled: Bool) {
        guard enabled else { return }
        copyPlayer?.currentTime = 0
        copyPlayer?.play()
    }

    public func playPasteSound(enabled: Bool) {
        guard enabled else { return }
        pastePlayer?.currentTime = 0
        pastePlayer?.play()
    }

    public func writeToPasteboard(_ clip: CapturedClip, asPlainText: Bool = false) {
        let pb = NSPasteboard.general
        pb.clearContents()

        switch clip.kind {
        case .file:
            let urls = clip.filePaths.map { URL(fileURLWithPath: $0) as NSURL }
            pb.writeObjects(urls)
        case .color:
            if let hex = clip.colorHex, let color = NSColor(hex: hex) {
                pb.writeObjects([color])
                pb.setString(hex, forType: .string)
            }
        case .image:
            if let b64 = clip.imagePNGBase64,
               let data = Data(base64Encoded: b64),
               let img = NSImage(data: data) {
                pb.writeObjects([img])
            }
        case .text, .link:
            if !asPlainText {
                if let rtfB64 = clip.rtfBase64, let rtfData = Data(base64Encoded: rtfB64) {
                    pb.setData(rtfData, forType: .rtf)
                }
                if let html = clip.htmlString {
                    pb.setString(html, forType: .html)
                }
            }
            if let text = clip.plainText ?? clip.urlString {
                pb.setString(text, forType: .string)
            }
        }

        ClipboardMonitor.shared.markInternalPasteboardWrite()
    }

    public func writePlainStringToPasteboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        ClipboardMonitor.shared.markInternalPasteboardWrite()
    }

    public var isAccessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    public func requestAccessibilityIfNeeded() {
        let opts = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    }

    public func pasteToFrontmostApp(delay: TimeInterval = 0.12) {
        guard AXIsProcessTrusted() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            let src = CGEventSource(stateID: .hidSystemState)
            let vKey = CGKeyCode(kVK_ANSI_V)
            if let down = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: true),
               let up = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: false) {
                down.flags = .maskCommand
                up.flags = .maskCommand
                down.post(tap: .cghidEventTap)
                up.post(tap: .cghidEventTap)
            }
        }
    }
}
