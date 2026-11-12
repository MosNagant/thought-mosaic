import XCTest
@testable import MosaicCore

final class CategoryTests: XCTestCase {
    func testLegacyArchiveKeepsNotesAndDraftWithoutCategory() throws {
        let id = UUID().uuidString
        let note = "{\"id\":\"\(id)\",\"text\":\"旧记录\",\"tags\":[\"参考\"],\"attachments\":[],\"createdAt\":0,\"updatedAt\":0}"
        let data = Data("{\"schemaVersion\":1,\"notes\":[\(note)],\"draft\":\(note)}".utf8)
        let archive = try JSONDecoder().decode(MosaicArchive.self, from: data)
        XCTAssertEqual(archive.notes[0].text, "旧记录")
        XCTAssertEqual(archive.notes[0].resolvedCategory, .daily)
        XCTAssertEqual(archive.draft?.id, archive.notes[0].id)
        XCTAssertEqual(archive.draft?.tags, ["参考"])
    }

    func testCategoryChangeSurvivesSaveAndKeepsIdentity() throws {
        var archive = MosaicArchive()
        var note = MosaicNote(text: "沿途的颜色", category: .travel)
        try archive.save(note)
        note.category = .ideas
        try archive.save(note)
        let decoded = try JSONDecoder().decode(MosaicArchive.self, from: JSONEncoder().encode(archive))
        XCTAssertEqual(decoded.notes.count, 1)
        XCTAssertEqual(decoded.notes[0].resolvedCategory, .ideas)
        XCTAssertEqual(decoded.notes[0].id, note.id)
    }
}
