import Foundation

public struct MosaicBoardCard: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID = UUID()
    public var noteID: UUID
    public var x: Double
    public var y: Double
    public init(noteID: UUID, x: Double, y: Double) { self.noteID = noteID; self.x = x; self.y = y }
}
public struct MosaicConnection: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID = UUID()
    public var from: UUID
    public var to: UUID
    public var reason: String
    public var isDemo: Bool
    public init(from: UUID, to: UUID, reason: String, isDemo: Bool = false) { self.from = from; self.to = to; self.reason = reason; self.isDemo = isDemo }
}
public struct MosaicBoard: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID = UUID()
    public var title: String
    public var detail: String = ""
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var cards: [MosaicBoardCard] = []
    public var connections: [MosaicConnection] = []
    public init(title: String, detail: String = "") { self.title = title; self.detail = detail }
    public mutating func add(_ noteID: UUID) {
        guard !cards.contains(where: { $0.noteID == noteID }) else { return }
        cards.append(.init(noteID: noteID, x: 105 + Double(cards.count % 3) * 210, y: 90 + Double(cards.count / 3) * 180)); updatedAt = Date()
    }
    public func demoSuggestions(notes: [MosaicNote]) -> [MosaicConnection] {
        let members = cards.compactMap { card in notes.first { $0.id == card.noteID } }
        var result: [MosaicConnection] = []
        for (index, a) in members.enumerated() {
            for b in members.dropFirst(index + 1) {
                guard !connections.contains(where: { ($0.from == a.id && $0.to == b.id) || ($0.from == b.id && $0.to == a.id) }) else { continue }
                let tags = a.tags.filter { tag in b.tags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame } }
                if !tags.isEmpty { result.append(.init(from: a.id, to: b.id, reason: "Shared tags: " + tags.joined(separator: "、"), isDemo: true)) }
            }
        }
        return result
    }
}
public struct MosaicProfile: Codable, Equatable, Sendable {
    public var name: String = "Liu Luyao"
    public var handle: String = "liuluyao"
    public var bio: String = ""
    public var avatar: MosaicAttachment?
    public init() {}
}
public extension MosaicArchive {
    var visibleBoards: [MosaicBoard] { (boards ?? []).sorted { $0.updatedAt > $1.updatedAt } }
    var allTags: [String] { MosaicNote.normalizedTags((customTags ?? []) + notes.flatMap(\.tags) + (homeTags ?? [])) }
    static var homeTagLimit: Int { 6 }
    var visibleHomeTags: [String] {
        let available = allTags
        return Array(MosaicNote.normalizedTags(homeTags ?? available).compactMap { name in
            available.first { $0.caseInsensitiveCompare(name) == .orderedSame }
        }.prefix(Self.homeTagLimit))
    }
    func records(tag: String) -> [MosaicNote] {
        notes.filter { $0.deletedAt == nil && $0.tags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame } }
    }
    mutating func setHomeTags(_ tags: [String]) {
        homeTags = Array(MosaicNote.normalizedTags(tags).compactMap { name in
            allTags.first { $0.caseInsensitiveCompare(name) == .orderedSame }
        }.prefix(Self.homeTagLimit))
    }
    mutating func saveBoard(_ board: MosaicBoard) { var value = board; value.updatedAt = Date(); boards = (boards ?? []).filter { $0.id != value.id } + [value] }
    mutating func trashNote(_ id: UUID, now: Date = Date()) {
        guard var note = notes.first(where: { $0.id == id }) else { return }
        customTags = allTags
        note.deletedAt = now; notes.removeAll { $0.id == id }; trash = (trash ?? []).filter { $0.id != id } + [note]
        removeDraft(id)
    }
    mutating func restoreNote(_ id: UUID) {
        guard var note = trash?.first(where: { $0.id == id }) else { return }
        note.deletedAt = nil; notes.removeAll { $0.id == id }; notes.insert(note, at: 0); trash?.removeAll { $0.id == id }
    }
    mutating func removePermanently(_ id: UUID) {
        trash?.removeAll { $0.id == id }
        for index in (boards ?? []).indices { boards?[index].cards.removeAll { $0.noteID == id }; boards?[index].connections.removeAll { $0.from == id || $0.to == id } }
    }
    mutating func renameTag(_ old: String, to new: String?) {
        let replacement = new.flatMap { MosaicNote.normalizedTags([$0]).first }
        func tags(_ values: [String]) -> [String] { MosaicNote.normalizedTags(values.flatMap { $0.caseInsensitiveCompare(old) == .orderedSame ? (replacement.map { [$0] } ?? []) : [$0] }) }
        for i in notes.indices { notes[i].tags = tags(notes[i].tags) }
        for i in (trash ?? []).indices { let value = tags(trash?[i].tags ?? []); trash?[i].tags = value }
        if draft != nil { let value = tags(draft?.tags ?? []); draft?.tags = value }
        for i in (additionalDrafts ?? []).indices { let value = tags(additionalDrafts?[i].tags ?? []); additionalDrafts?[i].tags = value }
        customTags = tags(customTags ?? [])
        if let selected = homeTags { homeTags = tags(selected) }
    }
}

/// First-launch wireframe examples. Existing archives are never replaced.
public extension MosaicArchive {
    static func wireframeExamples(now: Date = Date()) -> MosaicArchive {
        var result = MosaicArchive()
        let titles = ["Graduation show poster", "Large type & whitespace", "Curved composition", "Color blocks", "Stage lighting study"]
        let tags = [["Poster","Colors"],["Poster"],["Poster"],["Poster","Colors"],["Shows"]]
        result.notes = titles.enumerated().map { index,title in
            var note = MosaicNote(tags:tags[index],attachments:[.init(kind:.sample,filename:"")],createdAt:now.addingTimeInterval(Double(-index)*86400),updatedAt:now.addingTimeInterval(Double(-index)))
            note.titleText=title; note.category = index == 4 ? .ideas : .daily; return note
        }
        let boardNames = ["Figure pose reference","Visual style exploration","Future project ideas","Everyday inspiration","Audiovisual Performance"]
        let positions:[(Double,Double)] = [(10,0),(234,0),(125,116),(6,260),(234,260)]
        result.boards = boardNames.enumerated().map { index,title in
            var board=MosaicBoard(title:title,detail:index == 1 ? "Poster design, layout and color ideas." : "")
            board.createdAt = now.addingTimeInterval(-Double(index)*86400);board.updatedAt=now.addingTimeInterval(-Double(index))
            if index == 1 { board.cards=result.notes.enumerated().map { i,n in .init(noteID:n.id,x:positions[i].0,y:positions[i].1) };board.connections=[.init(from:result.notes[0].id,to:result.notes[2].id,reason:"Composition"),.init(from:result.notes[1].id,to:result.notes[2].id,reason:"Visual style"),.init(from:result.notes[2].id,to:result.notes[3].id,reason:"Color"),.init(from:result.notes[2].id,to:result.notes[4].id,reason:"Lighting")] }
            return board
        }
        result.customTags=["Poster","Colors","Shows","Typography","Photography","Sketches"]
        result.profile=MosaicProfile();return result
    }
}
