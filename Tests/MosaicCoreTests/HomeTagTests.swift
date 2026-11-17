import XCTest
@testable import MosaicCore

final class HomeTagTests: XCTestCase {
    func testLegacySelectionLimitEmptySelectionAndRenameMerge() throws {
        var archive = MosaicArchive()
        archive.customTags = ["Poster", "Colors", "Shows", "Typography", "Photo", "Sketch", "Travel"]
        XCTAssertEqual(archive.visibleHomeTags.count, 6)
        archive.setHomeTags(["Travel", "POSTER", "Poster", "missing"])
        XCTAssertEqual(archive.visibleHomeTags, ["Travel", "Poster"])
        archive.renameTag("Poster", to: "Travel")
        XCTAssertEqual(archive.visibleHomeTags, ["Travel"])
        archive.renameTag("Travel", to: nil)
        XCTAssertEqual(archive.visibleHomeTags, [])
        archive.setHomeTags([])
        let decoded = try JSONDecoder().decode(MosaicArchive.self, from: JSONEncoder().encode(archive))
        XCTAssertEqual(decoded.visibleHomeTags, [])
        let legacy = try JSONDecoder().decode(MosaicArchive.self, from: Data("{\"schemaVersion\":2,\"notes\":[],\"customTags\":[\"Legacy\"]}".utf8))
        XCTAssertEqual(legacy.visibleHomeTags, ["Legacy"])
    }
    func testSharedSaveUpdatesSameTagAndCountWithoutDuplicatingOrLosingDraft() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = MosaicRepository(directory: root.appendingPathComponent("App"))
        let inbox = MosaicShareInbox(directory: root.appendingPathComponent("Inbox"))
        var archive = MosaicArchive()
        let original = MosaicNote(text: "Original", tags: ["Poster"])
        try archive.save(original)
        archive.setHomeTags(["Poster"])
        archive.draft = MosaicNote(text: "Unfinished")
        try repo.write(archive)
        try inbox.publishTags(archive.allTags)
        XCTAssertEqual(try inbox.availableTags(), ["Poster"])
        let incoming = MosaicNote(text: "https://example.com/reference", tags: [" poster ", "Travel"])
        try inbox.submit(.init(note: incoming, media: [:]))
        XCTAssertEqual(try inbox.availableTags(), ["Poster", "Travel"])
        var imported = try inbox.importPending(into: repo).archive
        XCTAssertEqual(imported.visibleHomeTags, ["Poster"])
        XCTAssertEqual(imported.records(tag: "POSTER").count, 2)
        XCTAssertTrue(imported.records(tag: "Poster").contains { $0.id == incoming.id })
        XCTAssertEqual(imported.draft, archive.draft)
        XCTAssertEqual(try inbox.importPending(into: repo).archive.records(tag: "Poster").count, 2)
        imported.trashNote(incoming.id)
        XCTAssertEqual(imported.records(tag: "Poster").count, 1)
        imported.restoreNote(incoming.id)
        XCTAssertEqual(imported.records(tag: "Poster").count, 2)
        imported.renameTag("poster", to: "Reference")
        XCTAssertEqual(imported.visibleHomeTags, ["Reference"])
        XCTAssertEqual(imported.records(tag: "Reference").count, 2)
        imported.setTags([], for: original.id)
        imported.trashNote(incoming.id)
        XCTAssertEqual(imported.visibleHomeTags, ["Reference"])
        XCTAssertEqual(imported.records(tag: "Reference").count, 0)
    }
}
