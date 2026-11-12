import XCTest
@testable import MosaicCore

final class StructuredNoteTests: XCTestCase {
    func testStructuredOnlyNotePersistsAndIsSearchable() throws {
        var note = MosaicNote(); note.titleText = "本周计划"; note.textStyle = .quote
        note.checklist = [.init(text: "买颜料", isDone: true)]; note.table = [["海报", "周五"]]
        let repo = MosaicRepository(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: repo.directory) }
        var archive = MosaicArchive(); try archive.save(note); try repo.write(archive)
        let restored = try XCTUnwrap(repo.load().notes.first)
        XCTAssertEqual(restored.title, "本周计划"); XCTAssertEqual(restored.checklist, note.checklist); XCTAssertEqual(restored.table, note.table)
        var filter = MosaicNoteFilter(); filter.query = "颜料"; XCTAssertTrue(filter.matches(restored)); filter.query = "海报"; XCTAssertTrue(filter.matches(restored))
    }
    func testSchemaOneUpgradesWithoutLosingOldDataAndFutureSchemaIsRejected() throws {
        let repo = MosaicRepository(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: repo.directory) }
        try FileManager.default.createDirectory(at: repo.directory, withIntermediateDirectories: true)
        var archive = MosaicArchive(); try archive.save(MosaicNote(text: "旧记录")); archive.schemaVersion = 1
        try JSONEncoder().encode(archive).write(to: repo.archiveURL)
        let old = try repo.load(); XCTAssertEqual(old.notes.first?.text, "旧记录"); try repo.write(old); XCTAssertEqual(try repo.load().schemaVersion, 2)
        archive.schemaVersion = 99; let future = try JSONEncoder().encode(archive); try future.write(to: repo.archiveURL)
        XCTAssertThrowsError(try repo.load()); XCTAssertEqual(try Data(contentsOf: repo.archiveURL), future)
    }
}
