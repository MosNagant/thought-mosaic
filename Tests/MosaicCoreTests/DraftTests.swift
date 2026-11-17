import XCTest
@testable import MosaicCore

final class DraftTests: XCTestCase {
    func testLegacyDraftSurvivesMultipleDraftsReloadSaveAndDiscard() throws {
        let repo = MosaicRepository(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: repo.directory) }
        var archive = MosaicArchive()
        let old = MosaicNote(text:"Legacy draft",tags:["Poster"])
        archive.draft = old
        let legacy = try JSONEncoder().encode(archive)
        archive = try JSONDecoder().decode(MosaicArchive.self,from:legacy)
        let second = MosaicNote(text:"Another draft")
        archive.keepDraft(second)
        try repo.write(archive)
        archive = try repo.load()
        XCTAssertEqual(Set(archive.allDrafts.map(\.id)),Set([old.id,second.id]))
        var edited = old; edited.text = "Legacy draft revised"
        archive.keepDraft(edited)
        XCTAssertEqual(archive.allDrafts.count,2)
        try archive.save(edited)
        XCTAssertEqual(archive.allDrafts.map(\.id),[second.id])
        XCTAssertEqual(archive.notes.first?.text,"Legacy draft revised")
        archive.removeDraft(second.id)
        XCTAssertTrue(archive.allDrafts.isEmpty)
        XCTAssertEqual(archive.notes.count,1)
    }

    func testAllDraftMediaAreRetainedAndBackedUpWithoutPublishingDrafts() throws {
        let repo = MosaicRepository(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: repo.directory) }
        var archive = MosaicArchive()
        let file = try repo.importMedia(Data("unfinished attachment".utf8),kind:.file,extension:"txt")
        let first = MosaicNote(text:"First",tags:["Poster"],attachments:[file])
        try archive.save(first)
        var revision=first; revision.text="Unfinished revision"
        archive.keepDraft(revision)
        archive.keepDraft(MosaicNote(text:"Second",tags:["poster"]))
        archive.renameTag("poster",to:"Art")
        XCTAssertTrue(archive.allDrafts.allSatisfy { $0.tags == ["Art"] })
        try repo.pruneUnusedMedia(in:archive)
        XCTAssertTrue(FileManager.default.fileExists(atPath:try XCTUnwrap(repo.mediaURL(for:file)).path))
        let restored = try repo.importBackup(repo.backup(archive),into:MosaicArchive())
        XCTAssertEqual(restored.notes.count,1)
        XCTAssertEqual(restored.allDrafts.count,2)
        XCTAssertEqual(restored.allDrafts.first { $0.text == "Unfinished revision" }?.id,restored.notes.first?.id)
        let restoredFile = try XCTUnwrap(restored.allDrafts.first { !$0.attachments.isEmpty }?.attachments.first)
        XCTAssertNotEqual(restoredFile.filename,file.filename)
        XCTAssertEqual(try Data(contentsOf:XCTUnwrap(repo.mediaURL(for:restoredFile))),Data("unfinished attachment".utf8))
    }
}
