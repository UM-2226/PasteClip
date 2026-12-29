import AppKit
import SwiftUI

@MainActor
public final class CopyClipPopupWindowController: NSWindowController {
    private let store: CopyClipStore
    private let onSelectItem: (CopyClipItem) -> Void

    public init(store: CopyClipStore, onSelectItem: @escaping (CopyClipItem) -> Void) {
        self.store = store
        self.onSelectItem = onSelectItem

        // Exact PopupWindow.nib geometry: {600, 325}
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 325),
            styleMask: [.titled, .closable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "CopyClip"
        panel.level = .floating
        panel.center()
        panel.isReleasedWhenClosed = false
        super.init(window: panel)

        panel.contentView = NSHostingView(
            rootView: CopyClipPopupView(store: store) { [weak self] item in
                self?.hide()
                onSelectItem(item)
            }
        )
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func toggle() {
        guard let window else { return }
        if window.isVisible {
            hide()
        } else {
            show()
        }
    }

    public func show() {
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func hide() {
        window?.orderOut(nil)
    }
}

struct CopyClipPopupView: View {
    @ObservedObject var store: CopyClipStore
    let onSelect: (CopyClipItem) -> Void
    @State private var query: String = ""

    private var filtered: [CopyClipItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return store.clippings }
        return store.clippings.filter {
            $0.contents.localizedCaseInsensitiveContains(q) || $0.sourceAppName.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search clippings…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
            }
            .padding(12)
            .frame(height: 50)
            .background(Color(NSColor.textBackgroundColor))

            Divider()

            if filtered.isEmpty {
                VStack {
                    Spacer()
                    Text("No clippings found")
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else {
                List {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { idx, item in
                        HStack(spacing: 10) {
                            Image(systemName: "doc.on.clipboard")
                                .foregroundColor(.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.displayName)
                                    .font(.system(size: 13))
                                    .lineLimit(1)
                                Text("\(item.sourceAppName) • \(item.dateRecorded.formatted(date: .omitted, time: .shortened))")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if idx < 9 {
                                Text("⌘\(idx + 1)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onSelect(item)
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .frame(width: 600, height: 325)
    }
}
