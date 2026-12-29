import XCTest
@testable import PasteClip

@MainActor
final class PasteClipTests: XCTestCase {
    func testPasteStoreFilteringPinboardsAndErase() {
        let store = PasteStore(storageURL: nil)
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

        store.handleObservation(obs1)
        store.handleObservation(obs2)
        store.handleObservation(concealed)

        XCTAssertEqual(store.items.count, 2)
        store.selectedKindFilter = .link
        XCTAssertEqual(store.filteredItems.count, 1)
        XCTAssertEqual(store.filteredItems.first?.urlString, "https://example.com")

        store.selectedKindFilter = nil
        let pb = store.pinboards.first!
        store.pinItem(obs1.clip, to: pb.id)
        store.eraseHistory()

        // History cleared, pinned item preserved
        XCTAssertEqual(store.items.count, 1)
        XCTAssertEqual(store.items.first?.pinboardID, pb.id)
    }

    func testCopyClipStoreLimitsAndBlacklist() {
        let store = CopyClipStore(storageURL: nil)
        store.preferences.saveClippingsCount = 2

        for i in 1...3 {
            let obs = PasteboardObservation(
                clip: CapturedClip(kind: .text, plainText: "Item \(i)", sourceAppName: "Terminal", sourceBundleID: "com.apple.Terminal", checksum: "k\(i)"),
                isTransient: false,
                isConcealed: false
            )
            store.handleObservation(obs)
        }

        XCTAssertEqual(store.clippings.count, 2)
        XCTAssertEqual(store.clippings.first?.contents, "Item 3")

        // Blacklist Terminal
        let appID = store.sourceApps.first!.id
        store.toggleBlacklist(appID: appID)

        let blocked = PasteboardObservation(
            clip: CapturedClip(kind: .text, plainText: "Blocked", sourceAppName: "Terminal", sourceBundleID: "com.apple.Terminal", checksum: "k4"),
            isTransient: false,
            isConcealed: false
        )
        store.handleObservation(blocked)
        XCTAssertEqual(store.clippings.first?.contents, "Item 3")
    }
}
