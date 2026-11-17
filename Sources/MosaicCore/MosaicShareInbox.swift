import Foundation

/// Each extension submission is an immutable, atomic file. Only the main app
/// updates its archive, so sharing never races with or overwrites an open draft.
public struct MosaicShareInbox {
    public static let appGroup = "group.com.mosnagant.thoughtmosaic"
    public let directory: URL
    public init(directory: URL) { self.directory = directory }

    /// Only the main app publishes this catalog. The extension never writes the archive.
    public func publishTags(_ tags: [String]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try PropertyListEncoder().encode(MosaicNote.normalizedTags(tags))
            .write(to: directory.appendingPathComponent("tags.plist"), options: .atomic)
    }
    public func availableTags() throws -> [String] {
        let catalog = directory.appendingPathComponent("tags.plist")
        var tags = FileManager.default.fileExists(atPath: catalog.path)
            ? try PropertyListDecoder().decode([String].self, from: Data(contentsOf: catalog)) : []
        // Include tags created by earlier shares before the app has next opened.
        if FileManager.default.fileExists(atPath: directory.path) {
            for file in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) where file.pathExtension == "json" {
                if let data = try? Data(contentsOf: file), let item = try? JSONDecoder().decode(Item.self, from: data) { tags += item.note.tags }
            }
        }
        return MosaicNote.normalizedTags(tags)
    }

    public struct Item: Codable, Sendable {
        public var note: MosaicNote
        public var media: [String: Data]
        public init(note: MosaicNote, media: [String: Data]) { self.note = note; self.media = media }
    }
    public struct ImportReport {
        public var archive: MosaicArchive
        public var imported: [MosaicNote]
        public var failureCount: Int
    }
    public static func shared() throws -> MosaicShareInbox {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else {
            throw InboxError.unavailable
        }
        return MosaicShareInbox(directory: container.appendingPathComponent("CaptureInbox", isDirectory: true))
    }
    public enum InboxError: LocalizedError {
        case unavailable, invalidItem
        public var errorDescription: String? {
            switch self {
            case .unavailable: return "Shared storage is not configured. Enable the same App Group for the app and share extension in Xcode, then reinstall."
            case .invalidItem: return "The shared capture is incomplete or its image is too large. It has not been saved; please share it again."
            }
        }
    }
    private func validate(_ item: Item) throws {
        guard item.note.hasContent, item.note.attachments.count <= 5,
              item.media.values.reduce(0, { $0 + $1.count }) <= 25_000_000 else { throw InboxError.invalidItem }
        for attachment in item.note.attachments {
            guard [.photo, .screenshot].contains(attachment.kind),
                  attachment.filename == URL(fileURLWithPath: attachment.filename).lastPathComponent,
                  attachment.filename.hasSuffix(".jpg"),
                  let data = item.media[attachment.filename], !data.isEmpty else { throw InboxError.invalidItem }
        }
    }
    public func submit(_ item: Item) throws {
        try validate(item)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(item).write(to: directory.appendingPathComponent(item.note.id.uuidString + ".json"), options: .atomic)
    }
    public func importPending(into repository: MosaicRepository) throws -> ImportReport {
        var archive = try repository.load()
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return ImportReport(archive: archive, imported: [], failureCount: 0)
        }
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isRegularFileKey])
            .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        var imported: [MosaicNote] = [], failures = 0
        for file in files {
            do {
                let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                guard values.isRegularFile == true, values.isSymbolicLink != true, (values.fileSize ?? 0) <= 36_000_000 else { throw InboxError.invalidItem }
                let item = try JSONDecoder().decode(Item.self, from: Data(contentsOf: file))
                try validate(item)
                if !archive.notes.contains(where: { $0.id == item.note.id }) {
                    var note = item.note
                    note.attachments = try item.note.attachments.map { attachment in
                        try repository.importMedia(item.media[attachment.filename]!, kind: attachment.kind, extension: "jpg")
                    }
                    var next = archive
                    try next.save(note, now: item.note.updatedAt)
                    try repository.write(next)
                    archive = next
                    imported.append(note)
                }
                // A failed acknowledgement can safely be retried: the UUID is
                // already in the archive and will never create a duplicate.
                try FileManager.default.removeItem(at: file)
            } catch { failures += 1 }
        }
        return ImportReport(archive: archive, imported: imported, failureCount: failures)
    }
}
