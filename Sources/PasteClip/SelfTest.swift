import Foundation

@MainActor
enum PasteClipSelfTest {
    static func runAll() -> Int32 {
        var failures = 0
        func check(_ cond: Bool, _ msg: String) {
            if !cond {
                fputs("FAIL: \(msg)\n", stderr)
                failures += 1
            } else {
                print("PASS: \(msg)")
            }
        }

        // 1. PasteStore: filtering, pinboards, concealed filtering, eraseHistory
        let pasteStore = PasteStore(storageURL: nil)
        let obs1 = PasteboardObservation(
            clip: CapturedClip(kind: .text, plainText: "Hello World", sourceAppName: "Notes", sourceBundleID: "com.apple.Notes", checksum: "c1"),
            isTransient: false,
            isConcealed: false
        )
        let obs2 = PasteboardObservation(
            clip: CapturedClip(kind: .link, plainText: "https://example.com", urlString: "https://example.com", sourceAppName: "Safari", sourceBundleID: "com.apple.Safari", checksum: "c2"),
            isTransient: false,
            isConcealed: false
        )
        let concealed = PasteboardObservation(
            clip: CapturedClip(kind: .text, plainText: "secret123", sourceAppName: "1Password", sourceBundleID: "com.1password", checksum: "c3"),
            isTransient: false,
            isConcealed: true
        )
        let transient = PasteboardObservation(
            clip: CapturedClip(kind: .text, plainText: "temp", sourceAppName: "App", sourceBundleID: "com.test.app", checksum: "c4"),
            isTransient: true,
            isConcealed: false
        )

        pasteStore.handleObservation(obs1)
        pasteStore.handleObservation(obs2)
        pasteStore.handleObservation(concealed)
        pasteStore.handleObservation(transient)

        check(pasteStore.items.count == 2, "PasteStore ignores concealed and transient items")
        pasteStore.selectedKindFilter = .link
        check(pasteStore.filteredItems.count == 1 && pasteStore.filteredItems.first?.urlString == "https://example.com", "PasteStore filters by kind (.link)")
        pasteStore.selectedKindFilter = nil
        pasteStore.searchQuery = "Hello"
        check(pasteStore.filteredItems.count == 1 && pasteStore.filteredItems.first?.plainText == "Hello World", "PasteStore filters by search query")
        pasteStore.searchQuery = ""

        let pb = pasteStore.pinboards.first!
        pasteStore.pinItem(obs1.clip, to: pb.id)
        pasteStore.eraseHistory()
        check(pasteStore.items.count == 1 && pasteStore.items.first?.pinboardID == pb.id, "PasteStore eraseHistory preserves pinned items")

        // 2. CopyClipStore: retention limits, deduplication, blacklist
        let ccStore = CopyClipStore(storageURL: nil)
        ccStore.preferences.saveClippingsCount = 2
        for i in 1...3 {
            let obs = PasteboardObservation(
                clip: CapturedClip(kind: .text, plainText: "Item \(i)", sourceAppName: "Terminal", sourceBundleID: "com.apple.Terminal", checksum: "k\(i)"),
                isTransient: false,
                isConcealed: false
            )
            ccStore.handleObservation(obs)
        }
        check(ccStore.clippings.count == 2 && ccStore.clippings.first?.contents == "Item 3", "CopyClipStore enforces saveClippingsCount limit")

        if let appID = ccStore.sourceApps.first?.id {
            ccStore.toggleBlacklist(appID: appID)
            let blocked = PasteboardObservation(
                clip: CapturedClip(kind: .text, plainText: "Blocked", sourceAppName: "Terminal", sourceBundleID: "com.apple.Terminal", checksum: "k4"),
                isTransient: false,
                isConcealed: false
            )
            ccStore.handleObservation(blocked)
            check(ccStore.clippings.first?.contents == "Item 3", "CopyClipStore blocks blacklisted SourceApp")
        } else {
            check(false, "CopyClipStore recorded SourceApp")
        }

        return failures == 0 ? 0 : 1
    }
}
