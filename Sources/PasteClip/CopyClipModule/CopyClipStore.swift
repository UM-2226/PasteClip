import Carbon
import Foundation

public struct CopyClipPreferencesData: Codable, Sendable {
    public var saveClippingsCount: Int = 100
    public var displayClippingsCount: Int = 25
    public var shouldRecordClips: Bool = true
    public var confirmBeforeDeleting: Bool = true
    public var startAtLogin: Bool = false
    public var popupShortcut: ShortcutCombo = ShortcutCombo(
        keyCode: UInt32(kVK_ANSI_C),
        modifiers: UInt32(cmdKey | controlKey),
        displayString: "⌃⌘C"
    )

    public init() {}
}

private struct CopyClipPersistedState: Codable {
    var clippings: [CopyClipItem]
    var sourceApps: [CopyClipSourceApp]
    var preferences: CopyClipPreferencesData
}

@MainActor
public final class CopyClipStore: ObservableObject {
    @Published public var clippings: [CopyClipItem] = []
    @Published public var sourceApps: [CopyClipSourceApp] = []
    @Published public var preferences: CopyClipPreferencesData = CopyClipPreferencesData()

    private let storageURL: URL?

    public init(storageURL: URL? = CopyClipStore.defaultStorageURL()) {
        self.storageURL = storageURL
        load()
    }

    public static func defaultStorageURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("PasteClip", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("copyclip_store.json")
    }

    public var displayedClippings: [CopyClipItem] {
        Array(clippings.prefix(max(1, preferences.displayClippingsCount)))
    }

    public func handleObservation(_ obs: PasteboardObservation) {
        guard preferences.shouldRecordClips else { return }
        if obs.isConcealed { return }

        let bundleID = obs.clip.sourceBundleID
        let appName = obs.clip.sourceAppName
        if !appName.isEmpty && appName != "Unknown" {
            if let existing = sourceApps.first(where: { $0.bundleID == bundleID && $0.name == appName }) {
                if existing.isBlacklisted { return }
            } else {
                sourceApps.append(CopyClipSourceApp(name: appName, bundleID: bundleID, isBlacklisted: false))
            }
        }

        // CopyClip stores text/link/file-path strings
        guard let text = obs.clip.plainText ?? obs.clip.urlString, !text.isEmpty else { return }

        // Deduplicate by exact contents
        clippings.removeAll { $0.contents == text }
        let item = CopyClipItem(
            contents: text,
            dateRecorded: obs.clip.timestamp,
            type: obs.clip.kind.rawValue,
            sourceAppName: appName,
            sourceBundleID: bundleID
        )
        clippings.insert(item, at: 0)

        let limit = max(1, preferences.saveClippingsCount)
        if clippings.count > limit {
            clippings = Array(clippings.prefix(limit))
        }
        save()
    }

    public func clearClippings() {
        clippings.removeAll()
        save()
    }

    public func deleteClipping(id: UUID) {
        clippings.removeAll { $0.id == id }
        save()
    }

    public func toggleBlacklist(appID: String) {
        guard let idx = sourceApps.firstIndex(where: { $0.id == appID }) else { return }
        sourceApps[idx].isBlacklisted.toggle()
        save()
    }

    public func save() {
        guard let storageURL else { return }
        let state = CopyClipPersistedState(clippings: clippings, sourceApps: sourceApps, preferences: preferences)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: storageURL, options: .atomic)
        }
    }

    private func load() {
        guard let storageURL,
              let data = try? Data(contentsOf: storageURL),
              let state = try? JSONDecoder().decode(CopyClipPersistedState.self, from: data) else {
            return
        }
        self.clippings = state.clippings
        self.sourceApps = state.sourceApps
        self.preferences = state.preferences
    }
}
