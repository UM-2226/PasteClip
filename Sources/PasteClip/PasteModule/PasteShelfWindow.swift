import AppKit
import SwiftUI

// MARK: - Paste Main Shelf Window (Bottom Docked Floating Glass Panel)

@MainActor
public final class PasteShelfPanel: NSPanel {
    public override var canBecomeKey: Bool { true }
    public override var canBecomeMain: Bool { true }
}

@MainActor
public final class PasteShelfWindowController: NSWindowController {
    private let store: PasteStore
    private let onActivateClip: (CapturedClip, Bool) -> Void
    private let onOpenSettings: () -> Void
    private let onToggleStack: () -> Void

    public init(
        store: PasteStore,
        onActivateClip: @escaping (CapturedClip, Bool) -> Void,
        onOpenSettings: @escaping () -> Void,
        onToggleStack: @escaping () -> Void
    ) {
        self.store = store
        self.onActivateClip = onActivateClip
        self.onOpenSettings = onOpenSettings
        self.onToggleStack = onToggleStack

        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let panelRect = NSRect(x: screenFrame.minX + 12, y: screenFrame.minY + 12, width: screenFrame.width - 24, height: 332)

        let panel = PasteShelfPanel(
            contentRect: panelRect,
            styleMask: [.nonactivatingPanel, .borderless, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false

        super.init(window: panel)

        let rootView = PasteShelfView(
            store: store,
            onActivateClip: { [weak self] clip, plainText in
                self?.hide()
                onActivateClip(clip, plainText)
            },
            onOpenSettings: { [weak self] in
                self?.hide()
                onOpenSettings()
            },
            onToggleStack: { [weak self] in
                self?.hide()
                onToggleStack()
            },
            onClose: { [weak self] in
                self?.hide()
            }
        )
        panel.contentView = NSHostingView(rootView: rootView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func toggle() {
        guard let window else { return }
        if window.isVisible { hide() } else { show() }
    }

    public func show() {
        guard let window else { return }
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let height = max(290, min(480, window.frame.height))
        window.setFrame(
            NSRect(x: screenFrame.minX + 12, y: screenFrame.minY + 12, width: screenFrame.width - 24, height: height),
            display: true
        )
        window.sharingType = store.preferences.showDuringScreenSharing ? .readOnly : .none
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func hide() {
        window?.orderOut(nil)
    }
}

struct PasteShelfView: View {
    @ObservedObject var store: PasteStore
    let onActivateClip: (CapturedClip, Bool) -> Void
    let onOpenSettings: () -> Void
    let onToggleStack: () -> Void
    let onClose: () -> Void

    @State private var showSearch: Bool = false
    @State private var selectedClipID: UUID? = nil
    @State private var showNewPinboardAlert: Bool = false
    @State private var newPinboardName: String = ""
    @State private var showNewItemSheet: Bool = false
    @State private var newItemText: String = ""
    @State private var previewClip: CapturedClip? = nil

    var body: some View {
        ZStack {
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.22), lineWidth: 1)
                )

            VStack(spacing: 12) {
                // Centered Top Bar matching Paste screenshot
                HStack(spacing: 10) {
                    Spacer(minLength: 8)

                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            showSearch.toggle()
                            if !showSearch {
                                store.searchQuery = ""
                                store.selectedKindFilter = nil
                            }
                        }
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(showSearch ? .accentColor : .primary.opacity(0.8))
                            .frame(width: 28, height: 28)
                            .background(showSearch ? Color.accentColor.opacity(0.18) : Color.clear)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)

                    if showSearch {
                        HStack(spacing: 6) {
                            ForEach(ClipboardContentKind.allCases, id: \.self) { kind in
                                Button {
                                    store.selectedKindFilter = (store.selectedKindFilter == kind) ? nil : kind
                                } label: {
                                    Label(kind.displayName, systemImage: kind.systemImageName)
                                        .font(.system(size: 11, weight: .medium))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(store.selectedKindFilter == kind ? Color.accentColor : Color.primary.opacity(0.1))
                                        .foregroundColor(store.selectedKindFilter == kind ? .white : .primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                            TextField("Search", text: $store.searchQuery)
                                .textFieldStyle(.plain)
                                .frame(width: 150)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.08))
                        .clipShape(Capsule())
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                PinboardTabPill(
                                    title: "Clipboard",
                                    systemIcon: "clock.arrow.circlepath",
                                    colorHex: nil,
                                    isSelected: store.selectedPinboardID == nil
                                ) {
                                    store.selectedPinboardID = nil
                                }

                                ForEach(store.pinboards) { pb in
                                    PinboardTabPill(
                                        title: pb.name,
                                        systemIcon: nil,
                                        colorHex: pb.colorHex,
                                        isSelected: store.selectedPinboardID == pb.id
                                    ) {
                                        store.selectedPinboardID = pb.id
                                    }
                                    .contextMenu {
                                        Button("Delete Pinboard", role: .destructive) {
                                            store.deletePinboard(pb.id)
                                        }
                                    }
                                }

                                Button {
                                    newPinboardName = ""
                                    showNewPinboardAlert = true
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.primary.opacity(0.75))
                                        .frame(width: 24, height: 24)
                                }
                                .buttonStyle(.plain)
                                .help("Create Pinboard")
                            }
                        }
                    }

                    Spacer(minLength: 8)

                    Menu {
                        Button("New Text Item…") {
                            newItemText = ""
                            showNewItemSheet = true
                        }
                        Button("Paste Stack") { onToggleStack() }
                        Divider()
                        Button("Erase History…", role: .destructive) { store.eraseHistory() }
                        Button("Settings…") { onOpenSettings() }
                        Divider()
                        Button("Close") { onClose() }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.primary.opacity(0.8))
                            .frame(width: 28, height: 28)
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 28, height: 28)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                // Horizontal Card Strip
                if store.filteredItems.isEmpty {
                    VStack(spacing: 8) {
                        Spacer()
                        Image(systemName: "clipboard")
                            .font(.system(size: 30))
                            .foregroundColor(.secondary)
                        Text(store.selectedPinboardID == nil ? "History is empty" : "Pinboard is empty")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 14) {
                            ForEach(Array(store.filteredItems.enumerated()), id: \.element.id) { index, clip in
                                PasteItemCardView(
                                    clip: clip,
                                    shortcutIndex: index < 9 ? index + 1 : nil,
                                    isSelected: selectedClipID == clip.id || (selectedClipID == nil && index == 0),
                                    pinboards: store.pinboards,
                                    onSelect: { selectedClipID = clip.id },
                                    onActivate: { plain in onActivateClip(clip, plain) },
                                    onPreview: { previewClip = clip },
                                    onPinTo: { pbID in store.pinItem(clip, to: pbID) },
                                    onDelete: { store.deleteItem(clip) }
                                )
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 16)
                    }
                }
            }
        }
        .alert("Create Pinboard", isPresented: $showNewPinboardAlert) {
            TextField("Name", text: $newPinboardName)
            Button("Create") {
                let trimmed = newPinboardName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    store.createPinboard(name: trimmed)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $showNewItemSheet) {
            VStack(spacing: 12) {
                Text("New Text Item").font(.headline)
                TextEditor(text: $newItemText)
                    .frame(width: 360, height: 180)
                    .border(Color.secondary.opacity(0.3))
                HStack {
                    Button("Cancel") { showNewItemSheet = false }
                    Spacer()
                    Button("Save") {
                        let trimmed = newItemText.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            store.createTextItem(trimmed, pinboardID: store.selectedPinboardID)
                        }
                        showNewItemSheet = false
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding()
        }
        .sheet(item: $previewClip) { clip in
            PasteItemPreviewSheet(clip: clip, store: store) {
                previewClip = nil
            }
        }
    }
}

private struct PinboardTabPill: View {
    let title: String
    let systemIcon: String?
    let colorHex: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemIcon {
                    Image(systemName: systemIcon)
                        .font(.system(size: 11.5, weight: .medium))
                } else if let hex = colorHex, let nsColor = NSColor(hex: hex) {
                    Circle()
                        .fill(Color(nsColor))
                        .frame(width: 7, height: 7)
                }
                Text(title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(isSelected ? Color.primary.opacity(0.11) : Color.clear)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct PasteItemCardView: View {
    let clip: CapturedClip
    let shortcutIndex: Int?
    let isSelected: Bool
    let pinboards: [PastePinboard]
    let onSelect: () -> Void
    let onActivate: (Bool) -> Void
    let onPreview: () -> Void
    let onPinTo: (UUID) -> Void
    let onDelete: () -> Void

    @State private var isHovering = false

    private var headerColor: Color {
        switch clip.kind {
        case .text: return Color(red: 0.96, green: 0.78, blue: 0.25) // Paste warm yellow
        case .link: return Color(red: 0.16, green: 0.56, blue: 0.98) // Paste vibrant blue
        case .image: return Color(red: 0.92, green: 0.30, blue: 0.28) // Paste coral red
        case .file: return Color(red: 0.95, green: 0.55, blue: 0.18) // Paste orange
        case .color:
            if let hex = clip.colorHex, let c = NSColor(hex: hex) {
                return Color(c)
            }
            return Color(red: 0.94, green: 0.36, blue: 0.24)
        }
    }

    private var headerTextColor: Color {
        clip.kind == .text ? Color.black.opacity(0.82) : .white
    }

    private var appIcon: NSImage? {
        guard !clip.sourceBundleID.isEmpty,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: clip.sourceBundleID) else {
            return nil
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Card Header (~54pt) matching Paste screenshot
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(clip.title ?? clip.kind.displayName)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(headerTextColor)
                        .lineLimit(1)
                    Text(clip.timestamp, style: .relative)
                        .font(.system(size: 11))
                        .foregroundColor(headerTextColor.opacity(0.80))
                }
                Spacer()
                if let icon = appIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 34, height: 34)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else if let idx = shortcutIndex {
                    Text("⌘\(idx)")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.22))
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 54)
            .background(headerColor)

            // Card Body
            Group {
                switch clip.kind {
                case .image:
                    ZStack(alignment: .bottom) {
                        if let b64 = clip.imagePNGBase64,
                           let data = Data(base64Encoded: b64),
                           let img = NSImage(data: data) {
                            Image(nsImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .clipped()
                        } else {
                            Image(systemName: "photo").font(.largeTitle)
                        }
                        Text(clip.characterCountLabel)
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial)
                            .clipShape(Capsule())
                            .padding(.bottom, 8)
                    }
                case .color:
                    ZStack {
                        headerColor
                        Text(clip.colorHex ?? "")
                            .font(.system(size: 14, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.9))
                            .shadow(color: .black.opacity(0.25), radius: 2)
                    }
                case .file:
                    VStack(spacing: 8) {
                        Spacer()
                        Image(systemName: "doc.on.doc.fill")
                            .font(.system(size: 34))
                            .foregroundColor(.secondary)
                        Text(clip.previewText)
                            .font(.system(size: 12.5, weight: .medium))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                        Spacer()
                        Text(clip.characterCountLabel)
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                    .padding(12)
                case .link:
                    VStack(alignment: .leading, spacing: 6) {
                        Text(clip.previewText)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(4)
                        Spacer()
                        Text(clip.urlString ?? "")
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                case .text:
                    VStack(spacing: 4) {
                        Text(clip.previewText)
                            .font(.system(size: 12.5))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .lineLimit(7)
                        Text(clip.characterCountLabel)
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                    .padding(12)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(NSColor.windowBackgroundColor))
        }
        .frame(width: 248, height: 242)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    isSelected ? Color.accentColor : (isHovering ? Color.accentColor.opacity(0.6) : Color.primary.opacity(0.1)),
                    lineWidth: isSelected ? 2.5 : 1
                )
        )
        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
        .onHover { isHovering = $0 }
        .onTapGesture(count: 2) { onActivate(false) }
        .onTapGesture(count: 1) {
            onSelect()
            onActivate(false)
        }
        .contextMenu {
            Button("Paste to Active App") { onActivate(false) }
            Button("Paste as Plain Text") { onActivate(true) }
            Divider()
            Button("Edit / Preview") { onPreview() }
            Menu("Pin to") {
                ForEach(pinboards) { pb in
                    Button(pb.name) { onPinTo(pb.id) }
                }
            }
            if clip.kind == .file, let first = clip.filePaths.first {
                Button("Reveal in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: first)])
                }
            }
            if clip.kind == .link, let urlStr = clip.urlString, let url = URL(string: urlStr) {
                Button("Open") { NSWorkspace.shared.open(url) }
            }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
    }
}

private struct PasteItemPreviewSheet: View {
    let clip: CapturedClip
    @ObservedObject var store: PasteStore
    let onDone: () -> Void
    @State private var editedText: String = ""

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(clip.kind.displayName).font(.headline)
                Spacer()
                Text(clip.sourceAppName).foregroundColor(.secondary)
            }
            if clip.kind == .image,
               let b64 = clip.imagePNGBase64,
               let data = Data(base64Encoded: b64),
               let img = NSImage(data: data) {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 460, maxHeight: 320)
            } else {
                TextEditor(text: $editedText)
                    .frame(width: 460, height: 280)
                    .border(Color.secondary.opacity(0.3))
            }
            HStack {
                Button("Close") { onDone() }
                Spacer()
                if clip.kind == .text || clip.kind == .link {
                    Button("Save changes") {
                        store.updateText(clip, newText: editedText)
                        onDone()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding()
        .onAppear {
            editedText = clip.plainText ?? clip.urlString ?? ""
        }
    }
}

public struct VisualEffectBlur: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    public init(material: NSVisualEffectView.Material, blendingMode: NSVisualEffectView.BlendingMode) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
