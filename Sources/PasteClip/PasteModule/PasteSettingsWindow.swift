import AppKit
import SwiftUI

private enum PasteSettingsSection: String, CaseIterable, Identifiable {
    case general = "General"
    case privacy = "Privacy"
    case shortcuts = "Shortcuts"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .privacy: return "hand.raised"
        case .shortcuts: return "keyboard"
        }
    }
}

@MainActor
public final class PasteSettingsWindowController: NSWindowController {
    private let store: PasteStore

    public init(store: PasteStore) {
        self.store = store
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 430),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.center()
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.contentView = NSHostingView(rootView: PasteSettingsView(store: store))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func show() {
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct PasteSettingsView: View {
    @ObservedObject var store: PasteStore
    @State private var selectedSection: PasteSettingsSection = .general
    @State private var newBundleID: String = ""

    var body: some View {
        HStack(spacing: 0) {
            // Left Sidebar matching Paste Privacy screenshot
            VStack(alignment: .leading, spacing: 4) {
                ForEach(PasteSettingsSection.allCases) { section in
                    Button {
                        selectedSection = section
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: section.icon)
                                .frame(width: 18)
                            Text(section.rawValue)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(selectedSection == section ? Color.accentColor : Color.clear)
                        .foregroundColor(selectedSection == section ? .white : .primary)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(12)
            .frame(width: 165)
            .background(Color(NSColor.windowBackgroundColor).opacity(0.6))

            Divider()

            // Right Detail Pane
            VStack(alignment: .leading, spacing: 0) {
                Text(selectedSection.rawValue)
                    .font(.headline)
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 8)

                switch selectedSection {
                case .general:
                    Form {
                        Section("Application") {
                            Toggle("Show in Menu Bar", isOn: $store.preferences.showMenuBarIcon)
                            Toggle("Sound effects", isOn: $store.preferences.enableSoundEffects)
                            Picker("Keep History", selection: $store.preferences.historyRetention) {
                                ForEach(PasteHistoryRetention.allCases, id: \.self) { r in
                                    Text(r.rawValue).tag(r)
                                }
                            }
                        }
                        Section("Paste Items") {
                            Toggle("To active app (Direct Paste)", isOn: $store.preferences.enableDirectPaste)
                            Toggle("Always paste as Plain Text", isOn: $store.preferences.alwaysPasteAsPlainText)
                            if !PasteHelper.shared.isAccessibilityGranted {
                                HStack {
                                    Text("Accessibility access required for Direct Paste")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Spacer()
                                    Button("Enable") { PasteHelper.shared.requestAccessibilityIfNeeded() }
                                }
                            }
                        }
                    }
                    .formStyle(.grouped)

                case .privacy:
                    Form {
                        Section {
                            Toggle(isOn: $store.preferences.showDuringScreenSharing) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Show during screen sharing")
                                    Text("Allow Paste to appear to others when you share your screen.")
                                        .font(.caption).foregroundColor(.secondary)
                                }
                            }
                            Toggle(isOn: $store.preferences.generateLinkPreviews) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Generate link previews")
                                    Text("Download web content for previews; may activate one-time links.")
                                        .font(.caption).foregroundColor(.secondary)
                                }
                            }
                            Toggle(isOn: $store.preferences.ignoreConfidential) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Ignore confidential content")
                                    Text("Do not save passwords and sensitive data when detected.")
                                        .font(.caption).foregroundColor(.secondary)
                                }
                            }
                            Toggle(isOn: $store.preferences.ignoreTransient) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Ignore transient content")
                                    Text("Do not save temporary data generated by other apps.")
                                        .font(.caption).foregroundColor(.secondary)
                                }
                            }
                        }

                        Section("Ignore Applications") {
                            HStack {
                                TextField("Bundle ID (e.g. com.apple.Passwords)", text: $newBundleID)
                                Button("Add") {
                                    let trimmed = newBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
                                    if !trimmed.isEmpty && !store.preferences.ignoredBundleIDs.contains(trimmed) {
                                        store.preferences.ignoredBundleIDs.append(trimmed)
                                        newBundleID = ""
                                        store.save()
                                    }
                                }
                            }
                            List {
                                ForEach(store.preferences.ignoredBundleIDs, id: \.self) { bid in
                                    HStack {
                                        Text(bid)
                                        Spacer()
                                        Button("Remove") {
                                            store.preferences.ignoredBundleIDs.removeAll { $0 == bid }
                                            store.save()
                                        }
                                        .buttonStyle(.link)
                                    }
                                }
                            }
                            .frame(height: 80)
                        }
                    }
                    .formStyle(.grouped)

                case .shortcuts:
                    Form {
                        Section("Keyboard Shortcuts") {
                            LabeledContent("Activate Paste", value: store.preferences.activateShortcut.displayString)
                            LabeledContent("Activate Paste Stack", value: store.preferences.pasteStackShortcut.displayString)
                            LabeledContent("Quick Paste", value: "⌘1 – ⌘9")
                        }
                    }
                    .formStyle(.grouped)
                }
            }
        }
        .frame(width: 600, height: 430)
        .onChange(of: store.preferences.showMenuBarIcon) { _ in store.save() }
        .onChange(of: store.preferences.enableSoundEffects) { _ in store.save() }
        .onChange(of: store.preferences.enableDirectPaste) { _ in store.save() }
        .onChange(of: store.preferences.alwaysPasteAsPlainText) { _ in store.save() }
        .onChange(of: store.preferences.historyRetention) { _ in store.save() }
        .onChange(of: store.preferences.ignoreConfidential) { _ in store.save() }
        .onChange(of: store.preferences.ignoreTransient) { _ in store.save() }
        .onChange(of: store.preferences.showDuringScreenSharing) { _ in store.save() }
    }
}
