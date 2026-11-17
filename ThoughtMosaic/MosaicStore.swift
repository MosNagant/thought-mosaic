import SwiftUI
import UIKit

@MainActor
final class MosaicStore: ObservableObject {
    @Published private(set) var archive = MosaicArchive()
    @Published var message: String?
    @Published var savedSuccessfully = false
    @Published private(set) var loadFailed = false
    @Published var requestedEntry: CaptureEntry?
    @Published var sharedImportCount = 0
    let repository: MosaicRepository

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let arguments = ProcessInfo.processInfo.arguments
        let testing = arguments.contains("--ui-testing")
        if testing { UserDefaults.standard.set(false, forKey: "findUsesList") }
        let testID = arguments.first { $0.hasPrefix("--test-session=") }
            .flatMap { UUID(uuidString: String($0.dropFirst("--test-session=".count))) }
        let folder = testing ? "MosaicUITests/\(testID?.uuidString ?? "Default")" : "ThoughtMosaic"
        repository = MosaicRepository(directory: base.appendingPathComponent(folder))
        do { if !FileManager.default.fileExists(atPath:repository.archiveURL.path) && (!testing || arguments.contains("--wireframe-demo")) { try repository.write(.wireframeExamples()) }; archive = try repository.load(); let old = archive; archive.expireTrash(); if archive != old { try repository.write(archive); try? repository.pruneUnusedMedia(in: archive) } }
        catch {
            loadFailed = true
            message = "Local records could not be read. Original files were kept.\n\(error.localizedDescription)"
        }
        publishSharedTags()
    }

    @discardableResult
    func save(_ note: MosaicNote) -> Bool {
        update { try $0.save(note) }
    }

    @discardableResult
    func favorite(_ note: MosaicNote) -> Bool {
        update { $0.setFavorite(note.isFavorite != true, for: note.id) }
    }

    @discardableResult
    func tags(_ tags: [String], for note: MosaicNote) -> Bool {
        update { $0.setTags(tags, for: note.id) }
    }

    @discardableResult
    func keepDraft(_ note: MosaicNote) -> Bool {
        update {
            if note.hasContent { $0.draft = note }
            else if $0.draft?.id == note.id { $0.draft = nil }
        }
    }

    @discardableResult
    func discardDraft(id: UUID) -> Bool {
        update { if $0.draft?.id == id { $0.draft = nil } }
    }

    @discardableResult
    func update(_ change: (inout MosaicArchive) throws -> Void) -> Bool {
        guard !loadFailed else {
            message = "Local records could not be loaded. Writing is paused to protect your files."
            return false
        }
        do {
            var next = archive
            try change(&next)
            try repository.write(next)
            archive = next
            publishSharedTags()
            return true
        } catch {
            message = "Could not save. Your content is still in the editor.\n\(error.localizedDescription)"
            return false
        }
    }

    func importBackup(_ data: Data) -> Bool {
        guard !loadFailed else { return false }
        do { archive = try repository.importBackup(data, into: archive); publishSharedTags(); return true }
        catch { message = "Could not import the backup. Existing records were kept.\n\(error.localizedDescription)"; return false }
    }
    func permanentlyDelete(_ id: UUID) {
        if update({ $0.removePermanently(id) }) { try? repository.pruneUnusedMedia(in: archive) }
    }

    func importImage(_ image: UIImage, kind: MosaicAttachment.Kind = .photo) throws -> MosaicAttachment {
        let maxSide: CGFloat = 2000
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            UIColor.white.setFill(); UIRectFill(CGRect(origin: .zero, size: size))
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let data = resized.jpegData(compressionQuality: 0.85) else { throw MosaicError.invalidAttachment }
        return try repository.importMedia(data, kind: kind, extension: "jpg")
    }

    @discardableResult
    func importSharedCaptures() -> Bool {
        guard !loadFailed, !ProcessInfo.processInfo.arguments.contains("--ui-testing") else { return false }
        do {
            let report = try MosaicShareInbox.shared().importPending(into: repository)
            archive = report.archive
            publishSharedTags()
            sharedImportCount += report.imported.count
            if report.failureCount > 0 { message = "\(report.failureCount) shared captures could not be imported. Originals were kept and will be retried next time." }
            return !report.imported.isEmpty
        } catch MosaicShareInbox.InboxError.unavailable {
            // The main app remains usable on builds without provisioned App Groups.
            return false
        } catch { message = "Could not import shared captures. Original files were kept.\n\(error.localizedDescription)"; return false }
    }

    private func publishSharedTags() {
        guard !loadFailed, !ProcessInfo.processInfo.arguments.contains("--ui-testing") else { return }
        do { try MosaicShareInbox.shared().publishTags(archive.allTags) }
        catch MosaicShareInbox.InboxError.unavailable { }
        catch { message = "Records are saved, but tags could not be shared with the share extension. Reopen the app to retry." }
    }
}
