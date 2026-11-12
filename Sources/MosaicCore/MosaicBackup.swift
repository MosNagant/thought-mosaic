import Foundation

public struct MosaicBackup: Codable {
    public var format = "thought-mosaic-ios"
    public var version = 1
    public var archive: MosaicArchive
    public var media: [String: Data]
}
public extension MosaicArchive {
    var attachments: [MosaicAttachment] { (notes + (trash ?? []) + (draft.map { [$0] } ?? [])).flatMap(\.attachments) + (profile?.avatar.map { [$0] } ?? []) }
    mutating func expireTrash(now: Date = Date()) { for note in trash ?? [] where now.timeIntervalSince(note.deletedAt ?? now) >= 30 * 86400 { removePermanently(note.id) } }
}
public extension MosaicRepository {
    func backup(_ archive: MosaicArchive) throws -> Data {
        var media: [String: Data] = [:]
        for attachment in archive.attachments where attachment.kind != .sample {
            guard let url = mediaURL(for: attachment) else { throw MosaicError.invalidAttachment }
            media[attachment.filename] = try Data(contentsOf: url)
        }
        let result = try JSONEncoder().encode(MosaicBackup(archive: archive, media: media))
        guard result.count <= 100 * 1024 * 1024 else { throw MosaicError.invalidAttachment }
        return result
    }
    func importBackup(_ data: Data, into existing: MosaicArchive) throws -> MosaicArchive {
        guard data.count <= 100 * 1024 * 1024 else { throw MosaicError.invalidAttachment }
        let backup = try JSONDecoder().decode(MosaicBackup.self, from: data)
        guard backup.format == "thought-mosaic-ios", backup.version == 1, (1...2).contains(backup.archive.schemaVersion), backup.archive.notes.count <= 1000 else { throw MosaicError.unsupportedArchive }
        var imported = backup.archive
        let all = imported.notes + (imported.trash ?? []) + (imported.draft.map { [$0] } ?? [])
        let ids = Dictionary(Set(all.map(\.id)).map { ($0, UUID()) }, uniquingKeysWith: { a,_ in a })
        var mediaMap: [String: MosaicAttachment] = [:]
        for attachment in imported.attachments where attachment.kind != .sample {
            guard mediaURL(for: attachment) != nil, let value = backup.media[attachment.filename], value.count <= 25 * 1024 * 1024 else { throw MosaicError.invalidAttachment }
            let suffix = URL(fileURLWithPath: attachment.filename).pathExtension.lowercased()
            guard ["jpg","png","m4a","pdf","txt"].contains(suffix) else { throw MosaicError.invalidAttachment }
        }
        for board in imported.boards ?? [] {
            guard board.cards.allSatisfy({ ids[$0.noteID] != nil && $0.x.isFinite && $0.y.isFinite && (0...10000).contains($0.x) && (0...10000).contains($0.y) }), board.connections.allSatisfy({ ids[$0.from] != nil && ids[$0.to] != nil }) else { throw MosaicError.unsupportedArchive }
        }
        for attachment in imported.attachments where attachment.kind != .sample {
            if mediaMap[attachment.filename] == nil {
                let suffix = URL(fileURLWithPath: attachment.filename).pathExtension.lowercased()
                var added = try importMedia(backup.media[attachment.filename]!, kind: attachment.kind, extension: suffix, duration: attachment.duration)
                added.displayName = attachment.displayName; mediaMap[attachment.filename] = added
            }
        }
        func convert(_ note: MosaicNote) -> MosaicNote {
            var n = note; n.id = ids[n.id]!; n.attachments = n.attachments.map { a in a.kind == .sample ? a : mediaMap[a.filename]! }; return n
        }
        var result = existing
        result.notes += imported.notes.map(convert)
        result.trash = (result.trash ?? []) + (imported.trash ?? []).map(convert)
        // A restored draft becomes an independent saved copy, preserving an existing draft.
        if let draft = imported.draft, draft.hasContent { var n = convert(draft); if result.notes.contains(where: { $0.id == n.id }) { n.id = UUID() }; result.notes.append(n) }
        for i in (imported.boards ?? []).indices {
            imported.boards?[i].id = UUID()
            for c in (imported.boards?[i].cards ?? []).indices { let old = imported.boards![i].cards[c].noteID; imported.boards?[i].cards[c].noteID = ids[old]!; imported.boards?[i].cards[c].id = UUID() }
            for c in (imported.boards?[i].connections ?? []).indices { let old = imported.boards![i].connections[c]; imported.boards?[i].connections[c] = .init(from: ids[old.from]!, to: ids[old.to]!, reason: old.reason, isDemo: old.isDemo) }
        }
        result.boards = (result.boards ?? []) + (imported.boards ?? [])
        result.customTags = MosaicNote.normalizedTags((result.customTags ?? []) + (imported.customTags ?? []))
        if result.profile == nil { var profile = imported.profile; if let avatar = profile?.avatar { profile?.avatar = mediaMap[avatar.filename] }; result.profile = profile }
        try write(result)
        return result
    }
    func pruneUnusedMedia(in archive: MosaicArchive) throws {
        let names = Set(archive.attachments.map(\.filename))
        guard FileManager.default.fileExists(atPath: mediaDirectory.path) else { return }
        for url in try FileManager.default.contentsOfDirectory(at: mediaDirectory, includingPropertiesForKeys: nil) where !names.contains(url.lastPathComponent) { try FileManager.default.removeItem(at: url) }
    }
}
