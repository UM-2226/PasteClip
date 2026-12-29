import AppKit
import Carbon
import Foundation

public enum PasteHistoryRetention: String, Codable, CaseIterable, Sendable {
    case day = "Day"
    case week = "Week"
    case month = "Month"
    case year = "Year"
    case forever = "Forever"

    public var timeInterval: TimeInterval? {
        switch self {
        case .day: return 86400
        case .week: return 86400 * 7
        case .month: return 86400 * 30
        case .year: return 86400 * 365
        case .forever: return nil
        }
    }
}

public struct PastePreferencesData: Codable, Sendable {
    public var showMenuBarIcon: Bool = true
    public var enableSoundEffects: Bool = true
    public var enableDirectPaste: Bool = true
    public var alwaysPasteAsPlainText: Bool = false
    public var historyRetention: PasteHistoryRetention = .month
    public var ignoreConfidential: Bool = true
    public var ignoreTransient: Bool = true
    public var generateLinkPreviews: Bool = true
    public var showDuringScreenSharing: Bool = false
    public var ignoredBundleIDs: [String] = []
    public var activateShortcut: ShortcutCombo = ShortcutCombo(
        keyCode: UInt32(kVK_ANSI_V),
        modifiers: UInt32(cmdKey | shiftKey),
        displayString: "⇧⌘V"
    )
    public var pasteStackShortcut: ShortcutCombo = ShortcutCombo(
        keyCode: UInt32(kVK_ANSI_V),
        modifiers: UInt32(cmdKey | shiftKey | controlKey),
        displayString: "⌃⇧⌘V"
    )

    public init() {}
}

private struct PastePersistedState: Codable {
    var items: [CapturedClip]
    var pinboards: [PastePinboard]
    var preferences: PastePreferencesData
}

@MainActor
public final class PasteStore: ObservableObject {
    @Published public var items: [CapturedClip] = []
    @Published public var pinboards: [PastePinboard] = []
    @Published public var preferences: PastePreferencesData = PastePreferencesData()
    @Published public var selectedPinboardID: UUID? = nil // nil = Clipboard History
    @Published public var searchQuery: String = ""
    @Published public var selectedKindFilter: ClipboardContentKind? = nil
    @Published public var isPaused: Bool = false
    @Published public var pausedUntil: Date? = nil
    @Published public var pasteStack: [CapturedClip] = []
    @Published public var isPasteStackActive: Bool = false

    private let storageURL: URL?
    private var pauseTimer: Timer?

    public init(storageURL: URL? = PasteStore.defaultStorageURL()) {
        self.storageURL = storageURL
        load()
        if pinboards.isEmpty {
            pinboards = [
                PastePinboard(name: "Pinned", colorHex: "#FF9F0A"),
                PastePinboard(name: "Snippets", colorHex: "#30D158")
            ]
        }
    }

    public static func defaultStorageURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("PasteClip", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("paste_store.json")
    }

    public var filteredItems: [CapturedClip] {
        items.filter { item in
            if let selectedPinboardID {
                guard item.pinboardID == selectedPinboardID else { return false }
            } else {
                guard item.pinboardID == nil else { return false }
            }
            if let kind = selectedKindFilter, item.kind != kind {
                return false
            }
            let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            if !q.isEmpty {
                let hay = [item.title ?? "", item.plainText ?? "", item.urlString ?? "", item.sourceAppName, item.colorHex ?? ""]
                    .joined(separator: " ")
                return hay.localizedCaseInsensitiveContains(q)
            }
            return true
        }
    }

    public func handleObservation(_ obs: PasteboardObservation) {
        if isPaused {
            if let until = pausedUntil, Date() >= until {
                resume()
            } else {
                return
            }
        }
        if preferences.ignoreConfidential && obs.isConcealed { return }
        if preferences.ignoreTransient && obs.isTransient { return }
        if !obs.clip.sourceBundleID.isEmpty && preferences.ignoredBundleIDs.contains(obs.clip.sourceBundleID) {
            return
        }

        // Deduplicate in Clipboard History (move to front if identical checksum)
        if let idx = items.firstIndex(where: { $0.pinboardID == nil && $0.checksum == obs.clip.checksum }) {
            items.remove(at: idx)
        }
        items.insert(obs.clip, at: 0)

        if isPasteStackActive {
            pasteStack.append(obs.clip)
        }

        pruneExpiredHistory()
        save()
    }

    public func createTextItem(_ text: String, pinboardID: UUID? = nil) {
        let clip = CapturedClip(
            kind: .text,
            plainText: text,
            sourceAppName: "Paste",
            sourceBundleID: Bundle.main.bundleIdentifier ?? "",
            checksum: UUID().uuidString,
            pinboardID: pinboardID
        )
        items.insert(clip, at: 0)
        save()
    }

    public func pinItem(_ clip: CapturedClip, to pinboardID: UUID) {
        var copy = clip
        copy = CapturedClip(
            id: UUID(),
            title: clip.title,
            kind: clip.kind,
            plainText: clip.plainText,
            rtfBase64: clip.rtfBase64,
            htmlString: clip.htmlString,
            urlString: clip.urlString,
            filePaths: clip.filePaths,
            imagePNGBase64: clip.imagePNGBase64,
            colorHex: clip.colorHex,
            timestamp: Date(),
            sourceAppName: clip.sourceAppName,
            sourceBundleID: clip.sourceBundleID,
            checksum: clip.checksum,
            pinboardID: pinboardID
        )
        items.insert(copy, at: 0)
        save()
    }

    public func unpinItem(_ clip: CapturedClip) {
        items.removeAll { $0.id == clip.id }
        save()
    }

    public func deleteItem(_ clip: CapturedClip) {
        items.removeAll { $0.id == clip.id }
        save()
    }

    public func renameItem(_ clip: CapturedClip, title: String) {
        guard let idx = items.firstIndex(where: { $0.id == clip.id }) else { return }
        items[idx].title = title.isEmpty ? nil : title
        save()
    }

    public func updateText(_ clip: CapturedClip, newText: String) {
        guard let idx = items.firstIndex(where: { $0.id == clip.id }) else { return }
        let old = items[idx]
        items[idx] = CapturedClip(
            id: old.id,
            title: old.title,
            kind: old.kind,
            plainText: newText,
            rtfBase64: nil,
            htmlString: nil,
            urlString: old.urlString,
            filePaths: old.filePaths,
            imagePNGBase64: old.imagePNGBase64,
            colorHex: old.colorHex,
            timestamp: old.timestamp,
            sourceAppName: old.sourceAppName,
            sourceBundleID: old.sourceBundleID,
            checksum: old.checksum,
            pinboardID: old.pinboardID
        )
        save()
    }

    public func eraseHistory() {
        // Preserves pinned items and pinboards, matching Paste's alert.erase-history.text
        items.removeAll { $0.pinboardID == nil }
        save()
    }

    public func createPinboard(name: String, colorHex: String = "#0A84FF") {
        let pb = PastePinboard(name: name, colorHex: colorHex)
        pinboards.append(pb)
        selectedPinboardID = pb.id
        save()
    }

    public func renamePinboard(_ id: UUID, name: String) {
        guard let idx = pinboards.firstIndex(where: { $0.id == id }) else { return }
        pinboards[idx].name = name
        save()
    }

    public func deletePinboard(_ id: UUID) {
        pinboards.removeAll { $0.id == id }
        items.removeAll { $0.pinboardID == id }
        if selectedPinboardID == id {
            selectedPinboardID = nil
        }
        save()
    }

    public func pause(forMinutes minutes: Int?) {
        isPaused = true
        pauseTimer?.invalidate()
        if let minutes {
            let until = Date().addingTimeInterval(TimeInterval(minutes * 60))
            pausedUntil = until
            pauseTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(minutes * 60), repeats: false) { [weak self] _ in
                Task { @MainActor in
                    self?.resume()
                }
            }
        } else {
            pausedUntil = nil
        }
    }

    public func resume() {
        isPaused = false
        pausedUntil = nil
        pauseTimer?.invalidate()
        pauseTimer = nil
    }

    public func popPasteStack() -> CapturedClip? {
        guard !pasteStack.isEmpty else { return nil }
        return pasteStack.removeFirst()
    }

    public func pruneExpiredHistory() {
        guard let interval = preferences.historyRetention.timeInterval else { return }
        let cutoff = Date().addingTimeInterval(-interval)
        items.removeAll { $0.pinboardID == nil && $0.timestamp < cutoff }
    }

    public func save() {
        guard let storageURL else { return }
        let state = PastePersistedState(items: items, pinboards: pinboards, preferences: preferences)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: storageURL, options: .atomic)
        }
    }

    private func load() {
        guard let storageURL,
              let data = try? Data(contentsOf: storageURL),
              let state = try? JSONDecoder().decode(PastePersistedState.self, from: data) else {
            return
        }
        self.items = state.items
        self.pinboards = state.pinboards
        self.preferences = state.preferences
    }
}
