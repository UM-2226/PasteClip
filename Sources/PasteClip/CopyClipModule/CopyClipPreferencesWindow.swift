import AppKit
import SwiftUI

@MainActor
public final class CopyClipPreferencesWindowController: NSWindowController {
    private let store: CopyClipStore

    public init(store: CopyClipStore) {
        self.store = store
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 320),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "CopyClip Preferences"
        window.center()
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.contentView = NSHostingView(rootView: CopyClipPreferencesView(store: store))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func show() {
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct CopyClipPreferencesView: View {
    @ObservedObject var store: CopyClipStore

    var body: some View {
        TabView {
            // General Pane (PreferencesGeneral.nib: 420x230)
            Form {
                Stepper(
                    "Remember clippings: \(store.preferences.saveClippingsCount)",
                    value: $store.preferences.saveClippingsCount,
                    in: 10...1000,
                    step: 10
                )
                Stepper(
                    "Display clippings: \(store.preferences.displayClippingsCount)",
                    value: $store.preferences.displayClippingsCount,
                    in: 5...50,
                    step: 5
                )
                Toggle("Record clippings", isOn: $store.preferences.shouldRecordClips)
                Toggle("Start CopyClip at system startup", isOn: $store.preferences.startAtLogin)
                LabeledContent("Search Popup Shortcut", value: store.preferences.popupShortcut.displayString)
            }
            .formStyle(.grouped)
            .tabItem { Label("General", systemImage: "gearshape") }

            // Clips Pane (ClipsPreferencesViewController: 420x320)
            VStack(alignment: .leading, spacing: 8) {
                List {
                    ForEach(store.clippings) { item in
                        HStack {
                            Text(item.displayName)
                                .lineLimit(1)
                            Spacer()
                            Button("Delete") {
                                store.deleteClipping(id: item.id)
                            }
                            .buttonStyle(.link)
                        }
                    }
                }
                HStack {
                    Toggle("Confirm before deleting", isOn: $store.preferences.confirmBeforeDeleting)
                    Spacer()
                    Button("Clear All") {
                        store.clearClippings()
                    }
                }
            }
            .padding(12)
            .tabItem { Label("Clips", systemImage: "doc.on.doc") }

            // Exceptions Pane (PreferencesExceptions.nib: 420x320)
            VStack(alignment: .leading, spacing: 8) {
                Text("Select any applications you wish to blacklist.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                List {
                    ForEach(store.sourceApps) { app in
                        Toggle(isOn: Binding(
                            get: { app.isBlacklisted },
                            set: { _ in store.toggleBlacklist(appID: app.id) }
                        )) {
                            Text(app.name)
                        }
                    }
                }
            }
            .padding(12)
            .tabItem { Label("Exceptions", systemImage: "hand.raised") }

            // About Pane (PreferencesAbout.nib: 420x200)
            VStack(spacing: 12) {
                Image(systemName: "paperclip.circle.fill")
                    .font(.system(size: 44))
                    .foregroundColor(.accentColor)
                Text("CopyClip (Unified Module)")
                    .font(.headline)
                Text("Classic menu bar clipboard manager running inside PasteClip.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                Divider()
                HStack(spacing: 16) {
                    Text("FAQ").foregroundColor(.secondary)
                    Text("Fan Page").foregroundColor(.secondary)
                    Text("Twitter").foregroundColor(.secondary)
                    Text("FIPLAB.com").foregroundColor(.secondary)
                }
                .font(.caption)
            }
            .padding(16)
            .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 420, height: 320)
        .onChange(of: store.preferences.saveClippingsCount) { _ in store.save() }
        .onChange(of: store.preferences.displayClippingsCount) { _ in store.save() }
        .onChange(of: store.preferences.shouldRecordClips) { _ in store.save() }
        .onChange(of: store.preferences.confirmBeforeDeleting) { _ in store.save() }
        .onChange(of: store.preferences.startAtLogin) { _ in store.save() }
    }
}
