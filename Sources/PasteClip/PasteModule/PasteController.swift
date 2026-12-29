import AppKit
import Combine
import Foundation

@MainActor
public final class PasteController: NSObject, NSMenuDelegate {
    public let store: PasteStore
    public let statusItem: NSStatusItem
    private lazy var shelfController = PasteShelfWindowController(
        store: store,
        onActivateClip: { [weak self] clip, forcePlainText in
            self?.activateClip(clip, forcePlainText: forcePlainText)
        },
        onOpenSettings: { [weak self] in
            self?.openSettings()
        },
        onToggleStack: { [weak self] in
            self?.togglePasteStack()
        }
    )
    private lazy var stackController = PasteStackWindowController(
        store: store,
        onPopAndPaste: { [weak self] clip in
            self?.activateClip(clip, forcePlainText: false)
        }
    )
    private lazy var settingsController = PasteSettingsWindowController(store: store)
    private var cancellables = Set<AnyCancellable>()

    public init(store: PasteStore = PasteStore()) {
        self.store = store
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if store.preferences.ignoredBundleIDs.isEmpty {
            store.preferences.ignoredBundleIDs = [
                "com.apple.keychainaccess",
                "com.apple.Passwords"
            ]
        }

        configureStatusItem()
        registerHotKeys()

        store.$preferences
            .map(\.showMenuBarIcon)
            .removeDuplicates()
            .sink { [weak self] visible in
                self?.statusItem.isVisible = visible
            }
            .store(in: &cancellables)
    }

    private func configureStatusItem() {
        if let button = statusItem.button {
            if let url = Bundle.main.url(forResource: "paste_statusbar", withExtension: "png"),
               let img = NSImage(contentsOf: url) {
                img.size = NSSize(width: 18, height: 18)
                img.isTemplate = true
                button.image = img
            } else {
                let img = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Paste")
                img?.isTemplate = true
                button.image = img
            }
            button.toolTip = "Paste"
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    private func registerHotKeys() {
        HotKeyManager.shared.register(combo: store.preferences.activateShortcut) { [weak self] in
            self?.toggleShelf()
        }
        HotKeyManager.shared.register(combo: store.preferences.pasteStackShortcut) { [weak self] in
            self?.togglePasteStack()
        }
    }

    public func handleObservation(_ obs: PasteboardObservation) {
        let countBefore = store.items.count
        store.handleObservation(obs)
        if store.items.count >= countBefore && !store.isPaused {
            PasteHelper.shared.playCopySound(enabled: store.preferences.enableSoundEffects)
        }
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let openItem = NSMenuItem(title: "Activate Paste", action: #selector(toggleShelf), keyEquivalent: "V")
        openItem.keyEquivalentModifierMask = [.command, .shift]
        openItem.target = self
        menu.addItem(openItem)

        let stackItem = NSMenuItem(title: store.isPasteStackActive ? "Hide Paste Stack" : "Paste Stack", action: #selector(togglePasteStack), keyEquivalent: "")
        stackItem.target = self
        menu.addItem(stackItem)

        menu.addItem(.separator())

        if store.isPaused {
            let resumeItem = NSMenuItem(title: "Resume Paste", action: #selector(resumePaste), keyEquivalent: "")
            resumeItem.target = self
            menu.addItem(resumeItem)
        } else {
            let pauseMenu = NSMenu()
            let p15 = NSMenuItem(title: "Pause for 15 minutes", action: #selector(pause15), keyEquivalent: "")
            p15.target = self
            let p60 = NSMenuItem(title: "Pause for 1 hour", action: #selector(pause60), keyEquivalent: "")
            p60.target = self
            let pIndef = NSMenuItem(title: "Pause Indefinitely", action: #selector(pauseIndefinitely), keyEquivalent: "")
            pIndef.target = self
            pauseMenu.addItem(p15)
            pauseMenu.addItem(p60)
            pauseMenu.addItem(pIndef)

            let pauseParent = NSMenuItem(title: "Pause Paste", action: nil, keyEquivalent: "")
            pauseParent.submenu = pauseMenu
            menu.addItem(pauseParent)
        }

        let eraseItem = NSMenuItem(title: "Erase History…", action: #selector(eraseHistory), keyEquivalent: "")
        eraseItem.target = self
        menu.addItem(eraseItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let aboutItem = NSMenuItem(title: "About Paste", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit PasteClip", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc public func toggleShelf() {
        shelfController.toggle()
    }

    @objc public func togglePasteStack() {
        stackController.toggle()
    }

    @objc private func resumePaste() {
        store.resume()
    }

    @objc private func pause15() {
        store.pause(forMinutes: 15)
    }

    @objc private func pause60() {
        store.pause(forMinutes: 60)
    }

    @objc private func pauseIndefinitely() {
        store.pause(forMinutes: nil)
    }

    @objc private func eraseHistory() {
        let alert = NSAlert()
        alert.messageText = "Erase History?"
        alert.informativeText = "Pinned items and Pinboards won't be deleted. This action cannot be undone."
        alert.addButton(withTitle: "Erase")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn {
            store.eraseHistory()
        }
    }

    @objc public func openSettings() {
        settingsController.show()
    }

    @objc private func showAbout() {
        let alert = NSAlert()
        alert.messageText = "Paste (Unified Module)"
        alert.informativeText = "Clean-room Paste module running alongside CopyClip inside PasteClip."
        alert.runModal()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func activateClip(_ clip: CapturedClip, forcePlainText: Bool) {
        let plain = forcePlainText || store.preferences.alwaysPasteAsPlainText
        PasteHelper.shared.writeToPasteboard(clip, asPlainText: plain)
        PasteHelper.shared.playPasteSound(enabled: store.preferences.enableSoundEffects)
        if store.preferences.enableDirectPaste {
            PasteHelper.shared.pasteToFrontmostApp()
        }
    }
}
