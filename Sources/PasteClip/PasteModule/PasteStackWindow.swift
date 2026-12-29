import AppKit
import SwiftUI

@MainActor
public final class PasteStackWindowController: NSWindowController {
    private let store: PasteStore
    private let onPopAndPaste: (CapturedClip) -> Void

    public init(store: PasteStore, onPopAndPaste: @escaping (CapturedClip) -> Void) {
        self.store = store
        self.onPopAndPaste = onPopAndPaste

        let panel = NSPanel(
            contentRect: NSRect(x: 293, y: 500, width: 300, height: 360),
            styleMask: [.nonactivatingPanel, .borderless, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false

        super.init(window: panel)

        panel.contentView = NSHostingView(
            rootView: PasteStackView(
                store: store,
                onPopAndPaste: onPopAndPaste,
                onClose: { [weak self] in
                    self?.store.isPasteStackActive = false
                    self?.window?.orderOut(nil)
                }
            )
        )
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func toggle() {
        guard let window else { return }
        if window.isVisible {
            store.isPasteStackActive = false
            window.orderOut(nil)
        } else {
            store.isPasteStackActive = true
            window.makeKeyAndOrderFront(nil)
        }
    }
}

struct PasteStackView: View {
    @ObservedObject var store: PasteStore
    let onPopAndPaste: (CapturedClip) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.25), lineWidth: 1)
                )

            VStack(spacing: 10) {
                // Header matching Paste Stack screenshot: [Icon] Stack ... [Clear] [X]
                HStack(spacing: 8) {
                    Image(systemName: "p.circle.fill")
                        .font(.system(size: 16))
                    Text("Stack")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    if !store.pasteStack.isEmpty {
                        Button {
                            store.pasteStack.removeAll()
                        } label: {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 12.5))
                        }
                        .buttonStyle(.plain)
                        .help("Clear Stack")
                    }
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)

                if store.pasteStack.isEmpty {
                    Spacer()
                    Text("Copy items to queue them")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(store.pasteStack) { clip in
                                HStack(spacing: 10) {
                                    Text(clip.previewText)
                                        .font(.system(size: 12.5))
                                        .lineLimit(2)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    if clip.kind == .image,
                                       let b64 = clip.imagePNGBase64,
                                       let data = Data(base64Encoded: b64),
                                       let img = NSImage(data: data) {
                                        Image(nsImage: img)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 28, height: 28)
                                            .clipShape(RoundedRectangle(cornerRadius: 6))
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Color(NSColor.controlBackgroundColor).opacity(0.88))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .onTapGesture(count: 2) {
                                    if let i = store.pasteStack.firstIndex(where: { $0.id == clip.id }) {
                                        onPopAndPaste(store.pasteStack.remove(at: i))
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                }

                HStack {
                    Button("Paste Next") {
                        if let next = store.popPasteStack() {
                            onPopAndPaste(next)
                        }
                    }
                    .disabled(store.pasteStack.isEmpty)
                    Spacer()
                    Text("\(store.pasteStack.count) queued")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
        }
        .frame(minWidth: 264, minHeight: 280)
    }
}
