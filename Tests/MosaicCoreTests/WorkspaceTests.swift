import XCTest
@testable import MosaicCore

final class WorkspaceTests: XCTestCase {
    func testBatchTagRenameDoesNotCascadeAcrossGroups() {
        let a = MosaicNote(text: "Originally A", tags: ["A"])
        let b = MosaicNote(text: "Originally B", tags: ["B"])
        let c = MosaicNote(text: "Originally C", tags: ["C"])
        var archive = MosaicArchive()
        archive.notes = [a, b, c]
        archive.customTags = ["A", "B", "C"]
        archive.homeTags = ["A", "B"]
        archive.draft = MosaicNote(text: "Draft A", tags: ["A"])
        archive.additionalDrafts = [MosaicNote(text: "Draft B", tags: ["B"])]
        archive.trash = [MosaicNote(text: "Deleted shared reference", tags: ["A", "B"])]

        archive.renameTags(["A": "B", "B": "C"])

        XCTAssertEqual(archive.records(tag: "B").map(\.id), [a.id])
        XCTAssertEqual(Set(archive.records(tag: "C").map(\.id)), [b.id, c.id])
        XCTAssertEqual(archive.homeTags, ["B", "C"])
        XCTAssertEqual(archive.customTags, ["B", "C"])
        XCTAssertEqual(archive.draft?.tags, ["B"])
        XCTAssertEqual(archive.additionalDrafts?.first?.tags, ["C"])
        XCTAssertEqual(archive.trash?.first?.tags, ["B", "C"])
        XCTAssertEqual(archive.notes.map(\.updatedAt), [a.updatedAt, b.updatedAt, c.updatedAt])
    }

    func testBatchTagRenameSupportsSwapsAndIgnoresBlankNames() {
        var archive = MosaicArchive()
        archive.notes = [MosaicNote(text: "A", tags: ["A"]), MosaicNote(text: "B", tags: ["B"])]
        archive.homeTags = ["A", "B"]
        archive.renameTags(["a": " B ", "b": "A"])
        XCTAssertEqual(archive.notes[0].tags, ["B"])
        XCTAssertEqual(archive.notes[1].tags, ["A"])
        XCTAssertEqual(archive.homeTags, ["B", "A"])
        archive.renameTags(["A": " \n "])
        XCTAssertEqual(archive.notes[1].tags, ["A"])
        archive.renameTag("A", to: nil)
        XCTAssertEqual(archive.notes[1].tags, [])
        XCTAssertEqual(archive.homeTags, ["B"])
    }

    func testDenseBoardAddsWithoutOverlapsOrMovingExistingLayout() {
        var board = MosaicArchive.wireframeExamples().boards![1]
        let original = board.cards
        for _ in 0..<20 { board.add(UUID()) }
        XCTAssertEqual(Array(board.cards.prefix(original.count)), original)
        for index in original.count..<board.cards.count {
            let added = board.cards[index]
            for previous in board.cards.prefix(index) {
                let overlaps = added.x < previous.x + 128 + 12 && added.x + 128 + 12 > previous.x
                    && added.y < previous.y + 94 + 12 && added.y + 94 + 12 > previous.y
                XCTAssertFalse(overlaps)
            }
            XCTAssertTrue(added.y + 94 + 12 <= 170 || added.y >= 382)
        }
        XCTAssertGreaterThan(board.cards.last!.y, 430)
        let count = board.cards.count; board.add(board.cards[0].noteID)
        XCTAssertEqual(board.cards.count, count)
    }
    func testBoardLinksExplainOnlySharedTagsAndAvoidDuplicates() {
        var a = MosaicNote(text: "Poster", tags: ["Colors"]); a.isFavorite = true
        let b = MosaicNote(text: "Paint", tags: ["colors"]), c = MosaicNote(text: "Travel")
        var board = MosaicBoard(title: "Ideas"); [a,b,c].forEach { board.add($0.id) }; board.add(a.id)
        XCTAssertEqual(board.cards.count, 3)
        let links = board.demoSuggestions(notes: [a,b,c]); XCTAssertEqual(links.count, 1); XCTAssertTrue(links[0].reason.contains("Colors")); XCTAssertTrue(links[0].isDemo)
        board.connections = links; XCTAssertTrue(board.demoSuggestions(notes: [a,b,c]).isEmpty)
    }
    func testTrashRestoreExpiryAndTagMergePreserveOtherRecords() throws {
        var archive = MosaicArchive(); let a = MosaicNote(text: "A", tags: ["Old", "New"]), b = MosaicNote(text: "B", tags: ["Old"])
        try archive.save(a); try archive.save(b); archive.draft = b; archive.renameTag("old", to: "New")
        XCTAssertEqual(archive.notes.first?.tags, ["New"]); XCTAssertEqual(archive.draft?.tags, ["New"])
        var board = MosaicBoard(title: "Links"); board.add(a.id); board.add(b.id); board.connections = [.init(from: a.id, to: b.id, reason: "manual")]; archive.saveBoard(board)
        archive.trashNote(a.id); XCTAssertEqual(archive.notes.count, 1); archive.restoreNote(a.id); XCTAssertEqual(archive.notes.count, 2)
        let old = Date(timeIntervalSinceNow: -31*86400); archive.trashNote(a.id, now: old); archive.expireTrash()
        XCTAssertTrue(archive.trash?.isEmpty == true); XCTAssertEqual(archive.boards?.first?.cards.count, 1); XCTAssertTrue(archive.boards?.first?.connections.isEmpty == true); XCTAssertEqual(archive.notes.first?.id, b.id)
    }
    func testBackupRestoresIndependentCopiesWithMediaAndBoardReferences() throws {
        let repo = MosaicRepository(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)); defer { try? FileManager.default.removeItem(at: repo.directory) }
        var archive = MosaicArchive(); var a = MosaicNote(text: "A"); a.attachments = [try repo.importMedia(Data("PDF demo".utf8), kind: .file, extension: "pdf")]; a.isFavorite = true; a.checklist = [.init(text: "Do it", isDone: true)]
        let b = MosaicNote(text: "B"); try archive.save(a); try archive.save(b); archive.trashNote(b.id); archive.draft = MosaicNote(text: "Draft")
        var board = MosaicBoard(title: "Ideas"); board.add(a.id); board.add(b.id); board.connections = [.init(from: a.id, to: b.id, reason: "shared")]; archive.saveBoard(board)
        let backup = try repo.backup(archive); let restored = try repo.importBackup(backup, into: archive)
        XCTAssertEqual(restored.notes.count, 2); XCTAssertEqual(restored.trash?.count, 2); XCTAssertEqual(restored.boards?.count, 2); XCTAssertEqual(restored.draft, archive.draft)
        XCTAssertEqual(restored.allDrafts.count, 2)
        let copied = try XCTUnwrap(restored.notes.first { $0.id != a.id && $0.text == "A" }); XCTAssertEqual(copied.isFavorite, true); XCTAssertEqual(copied.checklist, a.checklist)
        XCTAssertNotEqual(copied.attachments[0].filename, a.attachments[0].filename); XCTAssertEqual(try Data(contentsOf: XCTUnwrap(repo.mediaURL(for: copied.attachments[0]))), Data("PDF demo".utf8))
        XCTAssertTrue(restored.boards!.last!.cards.contains { $0.noteID == copied.id })
        var invalid = try JSONDecoder().decode(MosaicBackup.self, from: backup); invalid.archive.boards?[0].cards[0].noteID = UUID()
        XCTAssertThrowsError(try repo.importBackup(JSONEncoder().encode(invalid), into: restored)); XCTAssertEqual(try repo.load(), restored)
    }
}
