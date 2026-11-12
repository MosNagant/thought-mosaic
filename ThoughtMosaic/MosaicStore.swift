import SwiftUI
import UIKit

@MainActor
final class MosaicStore: ObservableObject {
    @Published private(set) var archive = MosaicArchive()
    @Published var message: String?
    @Published private(set) var loadFailed = false
    @Published var requestedEntry: CaptureEntry?
    @Published var sharedImportCount = 0
    let repository: MosaicRepository

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let arguments = ProcessInfo.processInfo.arguments
        let testing = arguments.contains("--ui-testing")
        let testID = arguments.first { $0.hasPrefix("--test-session=") }
            .flatMap { UUID(uuidString: String($0.dropFirst("--test-session=".count))) }
        let folder = testing ? "MosaicUITests/\(testID?.uuidString ?? "Default")" : "ThoughtMosaic"
        repository = MosaicRepository(directory: base.appendingPathComponent(folder))
        do { archive = try repository.load(); let old = archive; archive.expireTrash(); if archive != old { try repository.write(archive); try? repository.pruneUnusedMedia(in: archive) } }
        catch {
            loadFailed = true
            message = "无法读取本地记录，原文件已保留。\n\(error.localizedDescription)"
        }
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
            message = "本地记录尚未成功读取，为保护原文件，暂时无法写入。"
            return false
        }
        do {
            var next = archive
            try change(&next)
            try repository.write(next)
            archive = next
            return true
        } catch {
            message = "保存失败，内容仍留在编辑页。\n\(error.localizedDescription)"
            return false
        }
    }

    func importBackup(_ data: Data) -> Bool {
        guard !loadFailed else { return false }
        do { archive = try repository.importBackup(data, into: archive); return true }
        catch { message = "备份未能导入，原有记录保持不变。\n\(error.localizedDescription)"; return false }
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
            sharedImportCount += report.imported.count
            if report.failureCount > 0 { message = "有 \(report.failureCount) 条分享暂时未能导入，原分享已保留，稍后打开 App 会重试。" }
            return !report.imported.isEmpty
        } catch MosaicShareInbox.InboxError.unavailable {
            // The main app remains usable on builds without provisioned App Groups.
            return false
        } catch { message = "分享内容暂时未能导入，原文件已保留。\n\(error.localizedDescription)"; return false }
    }
}
