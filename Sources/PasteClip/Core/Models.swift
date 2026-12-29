import AppKit
import Foundation

// MARK: - Shared Clipboard Capture Models

public enum ClipboardContentKind: String, Codable, CaseIterable, Sendable {
    case text
    case link
    case image
    case file
    case color

    public var displayName: String {
        switch self {
        case .text: return "Text"
        case .link: return "Link"
        case .image: return "Image"
        case .file: return "Files"
        case .color: return "Color"
        }
    }

    public var systemImageName: String {
        switch self {
        case .text: return "doc.text"
        case .link: return "link"
        case .image: return "photo"
        case .file: return "folder"
        case .color: return "paintpalette"
        }
    }
}

public struct CapturedClip: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var title: String?
    public let kind: ClipboardContentKind
    public let plainText: String?
    public let rtfBase64: String?
    public let htmlString: String?
    public let urlString: String?
    public let filePaths: [String]
    public let imagePNGBase64: String?
    public let colorHex: String?
    public let timestamp: Date
    public let sourceAppName: String
    public let sourceBundleID: String
    public let checksum: String
    public var pinboardID: UUID?

    public init(
        id: UUID = UUID(),
        title: String? = nil,
        kind: ClipboardContentKind,
        plainText: String? = nil,
        rtfBase64: String? = nil,
        htmlString: String? = nil,
        urlString: String? = nil,
        filePaths: [String] = [],
        imagePNGBase64: String? = nil,
        colorHex: String? = nil,
        timestamp: Date = Date(),
        sourceAppName: String = "Unknown",
        sourceBundleID: String = "",
        checksum: String,
        pinboardID: UUID? = nil
    ) {
        self.id = id
        self.title = title
        self.kind = kind
        self.plainText = plainText
        self.rtfBase64 = rtfBase64
        self.htmlString = htmlString
        self.urlString = urlString
        self.filePaths = filePaths
        self.imagePNGBase64 = imagePNGBase64
        self.colorHex = colorHex
        self.timestamp = timestamp
        self.sourceAppName = sourceAppName
        self.sourceBundleID = sourceBundleID
        self.checksum = checksum
        self.pinboardID = pinboardID
    }

    public var previewText: String {
        if let title, !title.isEmpty { return title }
        switch kind {
        case .text:
            return plainText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        case .link:
            return urlString ?? plainText ?? ""
        case .image:
            return "Image"
        case .file:
            if filePaths.count == 1, let first = filePaths.first {
                return URL(fileURLWithPath: first).lastPathComponent
            }
            return "\(filePaths.count) files"
        case .color:
            return colorHex ?? "Color"
        }
    }

    public var characterCountLabel: String {
        switch kind {
        case .text, .link:
            let count = (plainText ?? urlString ?? "").count
            return "\(count) characters"
        case .image:
            if let b64 = imagePNGBase64, let data = Data(base64Encoded: b64), let img = NSImage(data: data) {
                return "\(Int(img.size.width)) × \(Int(img.size.height))"
            }
            return "Image"
        case .file:
            return filePaths.count == 1 ? "1 file" : "\(filePaths.count) files"
        case .color:
            return colorHex ?? "Color"
        }
    }
}

public struct PastePinboard: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var colorHex: String

    public init(id: UUID = UUID(), name: String, colorHex: String = "#0A84FF") {
        self.id = id
        self.name = name
        self.colorHex = colorHex
    }
}

public struct CopyClipSourceApp: Identifiable, Codable, Equatable, Sendable {
    public var id: String { bundleID.isEmpty ? name : bundleID }
    public let name: String
    public let bundleID: String
    public var isBlacklisted: Bool

    public init(name: String, bundleID: String, isBlacklisted: Bool = false) {
        self.name = name
        self.bundleID = bundleID
        self.isBlacklisted = isBlacklisted
    }
}

public struct CopyClipItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let contents: String
    public var displayName: String
    public let dateRecorded: Date
    public let type: String
    public let sourceAppName: String
    public let sourceBundleID: String

    public init(
        id: UUID = UUID(),
        contents: String,
        displayName: String? = nil,
        dateRecorded: Date = Date(),
        type: String = "public.utf8-plain-text",
        sourceAppName: String = "Unknown",
        sourceBundleID: String = ""
    ) {
        self.id = id
        self.contents = contents
        let cleaned = contents
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let displayName {
            self.displayName = displayName
        } else if cleaned.count > 65 {
            self.displayName = String(cleaned.prefix(65)) + "…"
        } else {
            self.displayName = cleaned.isEmpty ? "(Empty)" : cleaned
        }
        self.dateRecorded = dateRecorded
        self.type = type
        self.sourceAppName = sourceAppName
        self.sourceBundleID = sourceBundleID
    }
}

public struct ShortcutCombo: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32
    public var displayString: String

    public init(keyCode: UInt32, modifiers: UInt32, displayString: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.displayString = displayString
    }
}
