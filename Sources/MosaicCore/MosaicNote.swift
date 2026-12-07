import Foundation

public enum MosaicCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case daily, ideas, travel, reading, feelings, plans
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .daily: return "Daily notes"
        case .ideas: return "Ideas"
        case .travel: return "Travel"
        case .reading: return "Reading"
        case .feelings: return "Feelings"
        case .plans: return "Plans"
        }
    }
    public var asset: String {
        switch self {
        case .daily: return "HomeCategoryDailyNotes"
        case .ideas: return "HomeCategoryIdeas"
        case .travel: return "HomeCategoryTravel"
        case .reading: return "HomeCategoryReading"
        case .feelings: return "HomeCategoryFeelings"
        case .plans: return "HomeCategoryPlans"
        }
    }
}

public enum MosaicTextStyle: String, Codable, CaseIterable, Sendable { case body, heading, quote, code }

public struct MosaicChecklistItem: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var text: String
    public var isDone: Bool
    public init(id: UUID = UUID(), text: String = "", isDone: Bool = false) { self.id = id; self.text = text; self.isDone = isDone }
}

public struct MosaicAttachment: Codable, Identifiable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case photo, screenshot, audio, sample, drawing, file }
    public var id: UUID
    public var kind: Kind
    public var filename: String
    public var duration: TimeInterval?
    public var displayName: String?

    public init(id: UUID = UUID(), kind: Kind, filename: String, duration: TimeInterval? = nil) {
        self.id = id
        self.kind = kind
        self.filename = filename
        self.duration = duration
    }

    public var label: String {
        switch kind {
        case .photo: return "Photos"
        case .screenshot: return "Screenshot"
        case .audio: return "Audio"
        case .sample: return "Example material"
        case .drawing: return "Sketch"
        case .file: return displayName ?? "Files"
        }
    }
}

public struct MosaicNote: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var text: String
    public var tags: [String]
    public var attachments: [MosaicAttachment]
    public var createdAt: Date
    public var updatedAt: Date
    public var category: MosaicCategory?
    public var isFavorite: Bool?
    public var deletedAt: Date?
    public var lastViewedAt: Date?
    public var titleText: String?
    public var textStyle: MosaicTextStyle?
    public var checklist: [MosaicChecklistItem]?
    public var table: [[String]]?
    public var resolvedCategory: MosaicCategory { category ?? .daily }

    public init(id: UUID = UUID(), text: String = "", tags: [String] = [],
                attachments: [MosaicAttachment] = [], createdAt: Date = Date(), updatedAt: Date = Date(),
                category: MosaicCategory? = .daily) {
        self.id = id
        self.text = text
        self.tags = tags
        self.attachments = attachments
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.category = category
    }

    public var hasContent: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !attachments.isEmpty
            || !(titleText ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || (checklist ?? []).contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            || (table ?? []).flatMap { $0 }.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    public var title: String {
        if let title = titleText?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty { return title }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? (checklist?.first(where: { !$0.text.isEmpty })?.text ?? table?.flatMap { $0 }.first(where: { !$0.isEmpty }) ?? attachments.first?.label ?? "Idea record") : String(value.split(whereSeparator: \.isNewline).first?.prefix(80) ?? "")
    }

    public static func normalizedTags(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.compactMap { value in
            let tag = String(value.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
            guard !tag.isEmpty, seen.insert(tag.lowercased()).inserted else { return nil }
            return tag
        }
    }
}

public struct MosaicArchive: Codable, Equatable, Sendable {
    public var schemaVersion: Int = 2
    public var notes: [MosaicNote] = []
    /// The latest draft retains the legacy archive key for existing installations.
    public var draft: MosaicNote?
    public var additionalDrafts: [MosaicNote]?
    public var boards: [MosaicBoard]?
    public var profile: MosaicProfile?
    public var customTags: [String]?
    /// nil uses the first six tags for older archives; [] intentionally hides all.
    public var homeTags: [String]?
    public var trash: [MosaicNote]?
    public init() {}

    public var allDrafts: [MosaicNote] {
        var seen = Set<UUID>()
        return ((draft.map { [$0] } ?? []) + (additionalDrafts ?? []))
            .filter { seen.insert($0.id).inserted }
            .enumerated().sorted { a, b in
                a.element.updatedAt == b.element.updatedAt ? a.offset < b.offset : a.element.updatedAt > b.element.updatedAt
            }.map(\.element)
    }
    public mutating func replaceDrafts(_ values: [MosaicNote]) {
        draft = values.first
        additionalDrafts = Array(values.dropFirst())
        let ordered = allDrafts
        draft = ordered.first
        additionalDrafts = Array(ordered.dropFirst())
    }
    public mutating func keepDraft(_ value: MosaicNote, now: Date = Date()) {
        guard value.hasContent else { removeDraft(value.id); return }
        var next = value
        next.updatedAt = now
        replaceDrafts([next] + allDrafts.filter { $0.id != value.id })
    }
    public mutating func removeDraft(_ id: UUID) {
        replaceDrafts(allDrafts.filter { $0.id != id })
    }

    public var recentTags: [String] {
        MosaicNote.normalizedTags(notes.sorted { $0.updatedAt > $1.updatedAt }.flatMap(\.tags) + allTags)
    }

    public mutating func save(_ value: MosaicNote, now: Date = Date()) throws {
        guard value.hasContent else { throw MosaicError.emptyNote }
        customTags = allTags
        var note = value
        note.lastViewedAt = notes.first(where: { $0.id == note.id })?.lastViewedAt ?? note.lastViewedAt
        note.updatedAt = now
        note.tags = MosaicNote.normalizedTags(note.tags)
        customTags = MosaicNote.normalizedTags((customTags ?? []) + note.tags)
        notes.removeAll { $0.id == note.id }
        notes.insert(note, at: 0)
        removeDraft(note.id)
    }

    public mutating func setFavorite(_ favorite: Bool, for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].isFavorite = favorite
        if draft?.id == id { draft?.isFavorite = favorite }
        for i in (additionalDrafts ?? []).indices where additionalDrafts?[i].id == id { additionalDrafts?[i].isFavorite = favorite }
    }

    public mutating func markViewed(_ id: UUID, now: Date = Date()) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].lastViewedAt = now
        if draft?.id == id { draft?.lastViewedAt = now }
        for i in (additionalDrafts ?? []).indices where additionalDrafts?[i].id == id { additionalDrafts?[i].lastViewedAt = now }
    }

    public mutating func setTags(_ tags: [String], for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        customTags = allTags
        notes[index].tags = MosaicNote.normalizedTags(tags)
        customTags = MosaicNote.normalizedTags((customTags ?? []) + notes[index].tags)
        if draft?.id == id { draft?.tags = notes[index].tags }
        for i in (additionalDrafts ?? []).indices where additionalDrafts?[i].id == id { additionalDrafts?[i].tags = notes[index].tags }
    }
}

public enum MosaicDateRange: String, CaseIterable, Sendable {
    case anyTime = "Any time", today = "Today", last7Days = "Last 7 days", last30Days = "Last 30 days"
}

public struct MosaicNoteFilter: Sendable {
    public var query = ""
    public var tag: String?
    public var category: MosaicCategory?
    public var favoritesOnly = false
    public var recentlyViewedOnly = false
    public var since: Date?
    /// Exclusive upper bound prevents tomorrow's records from appearing in a calendar-day range.
    public var before: Date?
    public var dateRange: MosaicDateRange = .anyTime
    public var dateRangeLabel: String { dateRange.rawValue }
    public init() {}
    public mutating func applyDateRange(_ range: MosaicDateRange, now: Date = Date(), calendar: Calendar = .current) {
        dateRange = range
        guard range != .anyTime else { since = nil; before = nil; return }
        let today = calendar.startOfDay(for: now)
        let days = range == .today ? 0 : (range == .last7Days ? 6 : 29)
        since = calendar.date(byAdding: .day, value: -days, to: today)
        before = calendar.date(byAdding: .day, value: 1, to: today)
    }
    public func matches(_ note: MosaicNote) -> Bool {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let searchable = [note.titleText ?? "", note.text, note.tags.joined(separator: " "), (note.checklist ?? []).map(\.text).joined(separator: " "), (note.table ?? []).flatMap { $0 }.joined(separator: " ")].joined(separator: " ")
        return (query.isEmpty || searchable.localizedCaseInsensitiveContains(query))
            && note.deletedAt == nil
            && (tag == nil || note.tags.contains { $0.caseInsensitiveCompare(tag!) == .orderedSame })
            && (category == nil || note.resolvedCategory == category)
            && (!favoritesOnly || note.isFavorite == true)
            && (!recentlyViewedOnly || note.lastViewedAt.map { $0 >= Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: Date()))! && $0 <= Date() } == true)
            && (since == nil || note.createdAt >= since!)
            && (before == nil || note.createdAt < before!)
    }
}

public enum MosaicError: LocalizedError {
    case emptyNote, unsupportedArchive, invalidAttachment
    public var errorDescription: String? {
        switch self {
        case .emptyNote: return "Write a thought or add an attachment before saving."
        case .unsupportedArchive: return "These records were created by a newer app version. Update the app to open them."
        case .invalidAttachment: return "Attachment could not be read. Please add it again."
        }
    }
}

/// Atomic archive replacement keeps the last successful save intact on failure.
public struct MosaicRepository {
    public let directory: URL
    public var archiveURL: URL { directory.appendingPathComponent("mosaic.json") }
    public var mediaDirectory: URL { directory.appendingPathComponent("Media", isDirectory: true) }

    public init(directory: URL) { self.directory = directory }

    public func load() throws -> MosaicArchive {
        guard FileManager.default.fileExists(atPath: archiveURL.path) else { return MosaicArchive() }
        let result = try JSONDecoder().decode(MosaicArchive.self, from: Data(contentsOf: archiveURL))
        guard (1...2).contains(result.schemaVersion) else { throw MosaicError.unsupportedArchive }
        return result
    }

    public func write(_ archive: MosaicArchive) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        var current = archive; current.schemaVersion = 2
        try encoder.encode(current).write(to: archiveURL, options: .atomic)
    }

    public func importMedia(_ data: Data, kind: MosaicAttachment.Kind, extension suffix: String,
                            duration: TimeInterval? = nil) throws -> MosaicAttachment {
        guard !data.isEmpty, data.count <= 25 * 1024 * 1024,
              ["jpg", "png", "m4a", "pdf", "txt"].contains(suffix.lowercased()) else { throw MosaicError.invalidAttachment }
        try FileManager.default.createDirectory(at: mediaDirectory, withIntermediateDirectories: true)
        let attachment = MosaicAttachment(kind: kind, filename: "\(UUID().uuidString).\(suffix)", duration: duration)
        try data.write(to: mediaDirectory.appendingPathComponent(attachment.filename), options: .atomic)
        return attachment
    }

    public func mediaURL(for attachment: MosaicAttachment) -> URL? {
        guard attachment.kind != .sample, !attachment.filename.isEmpty,
              attachment.filename == URL(fileURLWithPath: attachment.filename).lastPathComponent else { return nil }
        return mediaDirectory.appendingPathComponent(attachment.filename)
    }
}
