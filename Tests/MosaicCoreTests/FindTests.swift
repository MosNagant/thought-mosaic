import XCTest
@testable import MosaicCore

final class FindTests: XCTestCase {
    func testRecentlyViewedTracksActualOpenWithoutChangingContentOrDraft() throws {
        var archive = MosaicArchive()
        let note = MosaicNote(text: "Saved content")
        try archive.save(note)
        let originalUpdatedAt = archive.notes[0].updatedAt
        var draft = archive.notes[0]; draft.text = "Unfinished revision"; archive.keepDraft(draft)
        let opened = Date()
        archive.markViewed(note.id, now: opened)
        XCTAssertEqual(archive.notes[0].updatedAt, originalUpdatedAt)
        XCTAssertEqual(archive.notes[0].text, "Saved content")
        XCTAssertEqual(archive.allDrafts[0].text, "Unfinished revision")
        XCTAssertEqual(archive.allDrafts[0].lastViewedAt, opened)
        var filter = MosaicNoteFilter(); filter.recentlyViewedOnly = true
        XCTAssertTrue(filter.matches(archive.notes[0]))
        XCTAssertFalse(filter.matches(MosaicNote(text: "Never opened")))
        var old = archive.notes[0]; old.lastViewedAt = .distantPast
        XCTAssertFalse(filter.matches(old))
        try archive.save(draft)
        XCTAssertEqual(archive.notes[0].lastViewedAt, opened)
        let encoded = try JSONEncoder().encode(MosaicNote(text: "Old schema has no view history"))
        XCTAssertNil(try JSONDecoder().decode(MosaicNote.self, from: encoded).lastViewedAt)
    }
    func testDateRangesUseCalendarDaysAndExcludeFutureAndDeletedRecords() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 16))!
        let start = calendar.startOfDay(for: now)
        var filter = MosaicNoteFilter()
        filter.applyDateRange(.today, now: now, calendar: calendar)
        XCTAssertTrue(filter.matches(MosaicNote(text: "Midnight", createdAt: start)))
        XCTAssertFalse(filter.matches(MosaicNote(text: "Yesterday", createdAt: start.addingTimeInterval(-1))))
        XCTAssertFalse(filter.matches(MosaicNote(text: "Tomorrow", createdAt: start.addingTimeInterval(86400))))
        filter.applyDateRange(.last7Days, now: now, calendar: calendar)
        XCTAssertTrue(filter.matches(MosaicNote(text: "Seven calendar days", createdAt: start.addingTimeInterval(-6 * 86400))))
        XCTAssertFalse(filter.matches(MosaicNote(text: "Outside range", createdAt: start.addingTimeInterval(-6 * 86400 - 1))))
        filter.applyDateRange(.last30Days, now: now, calendar: calendar)
        XCTAssertTrue(filter.matches(MosaicNote(text: "Thirty days", createdAt: start.addingTimeInterval(-29 * 86400))))
        filter.applyDateRange(.anyTime, now: now, calendar: calendar)
        XCTAssertTrue(filter.matches(MosaicNote(text: "Old note", createdAt: .distantPast)))
        var trashed = MosaicNote(text: "Deleted", createdAt: now); trashed.deletedAt = now
        XCTAssertFalse(filter.matches(trashed))
    }

    func testDeleteUndoRetainsTagsBoardLinksAndText() throws {
        var archive = MosaicArchive.wireframeExamples()
        let note = archive.notes[0]
        let boards = archive.boards
        archive.trashNote(note.id)
        XCTAssertFalse(archive.notes.contains { $0.id == note.id })
        archive.restoreNote(note.id)
        XCTAssertEqual(archive.notes.first(where: { $0.id == note.id }), note)
        XCTAssertEqual(archive.boards, boards)
        XCTAssertEqual(archive.notes.filter { $0.tags.isEmpty }.count, 4)
    }

    func testUntitledBodyUsesOnlyFirstLineAsDisplayTitle() {
        let note = MosaicNote(text: "A short title\n\nA long body that must stay intact.")
        XCTAssertEqual(note.title, "A short title")
        XCTAssertEqual(note.text, "A short title\n\nA long body that must stay intact.")
    }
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
