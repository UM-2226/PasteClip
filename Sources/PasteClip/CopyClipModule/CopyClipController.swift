import AppKit
import Foundation

@MainActor
public final class CopyClipController: NSObject, NSMenuDelegate {
    public let store: CopyClipStore
    public let statusItem: NSStatusItem
    private lazy var popupController = CopyClipPopupWindowController(store: store) { [weak self] item in
        self?.activateClipping(item)
    }
    private lazy var preferencesController = CopyClipPreferencesWindowController(store: store)

    public init(store: CopyClipStore = CopyClipStore()) {
        self.store = store
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        configureStatusItem()
        HotKeyManager.shared.register(combo: store.preferences.popupShortcut) { [weak self] in
            self?.popupController.toggle()
        }
    }

    private func configureStatusItem() {
        if let button = statusItem.button {
            if let url = Bundle.main.url(forResource: "copyclip_statusbar", withExtension: "png"),
               let img = NSImage(contentsOf: url) {
                img.size = NSSize(width: 18, height: 18)
                img.isTemplate = true
                button.image = img
            } else {
                let img = NSImage(systemSymbolName: "paperclip", accessibilityDescription: "CopyClip")
                img?.isTemplate = true
                button.image = img
            }
            button.toolTip = "CopyClip"
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    public func handleObservation(_ obs: PasteboardObservation) {
        store.handleObservation(obs)
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let hintItem = NSMenuItem(title: "Select the clip you want to add to your clipboard", action: nil, keyEquivalent: "")
        hintItem.isEnabled = false
        menu.addItem(hintItem)
        menu.addItem(.separator())

        let displayed = store.displayedClippings
        if displayed.isEmpty {
            let emptyItem = NSMenuItem(title: "No Clippings Recorded", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        } else {
            for (index, item) in displayed.enumerated() {
                let keyEq: String
                if index < 9 {
                    keyEq = "\(index + 1)"
                } else if index == 9 {
                    keyEq = "0"
                } else {
                    keyEq = ""
                }
                let menuItem = NSMenuItem(title: item.displayName, action: #selector(selectClipping(_:)), keyEquivalent: keyEq)
                if index < 10 {
                    menuItem.keyEquivalentModifierMask = [.command]
                }
                menuItem.representedObject = item.id
                menuItem.target = self
                menu.addItem(menuItem)
            }
        }

        menu.addItem(.separator())

        let searchItem = NSMenuItem(title: "Search Clippings…", action: #selector(openSearchPopup), keyEquivalent: "")
        searchItem.target = self
        menu.addItem(searchItem)

        let clearItem = NSMenuItem(title: "Delete All History", action: #selector(clearClippings), keyEquivalent: "")
        clearItem.target = self
        menu.addItem(clearItem)

        let prefsItem = NSMenuItem(title: "Preferences…", action: #selector(openPreferences), keyEquivalent: "")
        prefsItem.target = self
        menu.addItem(prefsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func selectClipping(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let item = store.clippings.first(where: { $0.id == id }) else {
            return
        }
        activateClipping(item)
    }

    private func activateClipping(_ item: CopyClipItem) {
        PasteHelper.shared.writePlainStringToPasteboard(item.contents)
        PasteHelper.shared.pasteToFrontmostApp()
    }

    @objc private func openSearchPopup() {
        popupController.toggle()
    }

    @objc private func clearClippings() {
        if store.preferences.confirmBeforeDeleting {
            let alert = NSAlert()
            alert.messageText = "Clear Clippings"
            alert.informativeText = "Click the Clear button if you want to delete all recorded clippings."
            alert.addButton(withTitle: "Clear")
            alert.addButton(withTitle: "Cancel")
            if alert.runModal() == .alertFirstButtonReturn {
                store.clearClippings()
            }
        } else {
            store.clearClippings()
        }
    }

    @objc private func openPreferences() {
        preferencesController.show()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
