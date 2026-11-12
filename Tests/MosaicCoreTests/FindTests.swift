import XCTest
@testable import MosaicCore

final class FindTests: XCTestCase {
    func testSearchCombinesTagCategoryFavoriteAndDate() {
        var note = MosaicNote(text: "Graduation poster", tags: ["Colors"], createdAt: Date(timeIntervalSince1970: 100), category: .ideas)
        var filter = MosaicNoteFilter()
        filter.query = " POSTER "; filter.tag = "colors"; filter.category = .ideas
        XCTAssertTrue(filter.matches(note))
        filter.favoritesOnly = true
        XCTAssertFalse(filter.matches(note))
        note.isFavorite = true
        XCTAssertTrue(filter.matches(note))
        filter.since = Date(timeIntervalSince1970: 101)
        XCTAssertFalse(filter.matches(note))
        filter.since = nil; filter.category = .travel
        XCTAssertFalse(filter.matches(note))
    }
    func testMetadataEditsPreserveSavedTextAndUnfinishedDraft() throws {
        var archive = MosaicArchive()
        let note = MosaicNote(text: "Saved text")
        try archive.save(note)
        var draft = note; draft.text = "Unsaved revision"; archive.draft = draft
        archive.setFavorite(true, for: note.id)
        archive.setTags([" Poster ", "Poster"], for: note.id)
        let reloaded = try JSONDecoder().decode(MosaicArchive.self, from: JSONEncoder().encode(archive))
        XCTAssertEqual(reloaded.notes[0].text, "Saved text")
        XCTAssertEqual(reloaded.notes[0].isFavorite, true)
        XCTAssertEqual(reloaded.draft?.text, "Unsaved revision")
        XCTAssertEqual(reloaded.draft?.isFavorite, true)
        XCTAssertEqual(reloaded.draft?.tags, ["Poster"])
    }
}
