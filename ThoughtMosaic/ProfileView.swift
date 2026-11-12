import SwiftUI
import PhotosUI
import Charts
import UniformTypeIdentifiers

struct ProfileView: View {
    @EnvironmentObject private var store: MosaicStore
    let capture: (MosaicNote, CaptureEntry) -> Void
    private var profile: MosaicProfile { store.archive.profile ?? MosaicProfile() }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 18) {
                    if let avatar = profile.avatar, let url = store.repository.mediaURL(for: avatar) { AttachmentImage(url: url, label: "头像").frame(width: 76, height: 76).clipShape(Circle()) }
                    else { Image("ProfileAvatarPlaceholder").resizable().scaledToFit().frame(width: 76, height: 76) }
                    VStack(alignment: .leading, spacing: 6) { Text(profile.name).font(.title2.bold()); Text(profile.handle.isEmpty ? "本地个人资料" : "@" + profile.handle).font(.subheadline).foregroundStyle(.secondary); if !profile.bio.isEmpty { Text(profile.bio).font(.caption) } }
                    Spacer()
                }
                NavigationLink { EditProfileView(profile: profile) } label: { HStack { Text("完善个人资料"); Spacer(); Text("\(profile.completion)%"); Image(systemName: "chevron.right") }.font(.subheadline).padding(14).background(MosaicTheme.material, in: Capsule()) }
                profileLink("个人信息", asset: "ProfileIconUser1") { EditProfileView(profile: profile) }
                profileLink("记录与灵感板概览", asset: "ProfileIconChart") { OverviewView(capture: capture) }
                profileLink("标签管理", asset: "ProfileIconTag") { TagManagementView(capture: capture) }
                profileLink("最近删除", asset: "ProfileIconTrash") { TrashView() }
                profileLink("数据与隐私", asset: "ProfileIconShield") { DataPrivacyView() }
                Text("\(store.archive.notes.count) 条记录 · \(store.archive.visibleBoards.count) 个灵感板\n内容保存在此设备，云同步尚未接入。").font(.caption).foregroundStyle(.secondary).lineSpacing(6).padding(.top)
            }.padding(20).frame(maxWidth: 650).frame(maxWidth: .infinity)
        }.navigationTitle("我的").background(MosaicTheme.canvas)
    }
    private func profileLink<Content: View>(_ title: String, asset: String, @ViewBuilder destination: () -> Content) -> some View {
        NavigationLink(destination: destination) { HStack(spacing: 14) { Image(asset).resizable().scaledToFit().frame(width: 24, height: 24); Text(title); Spacer(); Image(systemName: "chevron.right").font(.caption) }.padding(18).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 22)) }.buttonStyle(.plain)
    }
}
private extension MosaicProfile {
    var completion: Int { [!name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name != "我的空间", !handle.isEmpty, !bio.isEmpty, avatar != nil].filter { $0 }.count * 25 }
}
struct EditProfileView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @State var profile: MosaicProfile
    @State private var photo: PhotosPickerItem?
    @State private var importing = false
    var body: some View {
        Form {
            Section {
                if let avatar = profile.avatar, let url = store.repository.mediaURL(for: avatar) { AttachmentImage(url: url, label: "头像").frame(height: 100) }
                PhotosPicker("更换头像", selection: $photo, matching: .images)
                if profile.avatar != nil { Button("移除头像", role: .destructive) { profile.avatar = nil } }
            }
            Section("名称") { TextField("名称", text: $profile.name).accessibilityIdentifier("profileName") }
            Section("个人标识（仅本地显示）") { TextField("例如 mosaic", text: $profile.handle).textInputAutocapitalization(.never) }
            Section("简介") { TextField("介绍一下自己", text: $profile.bio, axis: .vertical).lineLimit(3...5).onChange(of: profile.bio) { _, value in profile.bio = String(value.prefix(100)) }; Text("\(profile.bio.count)/100").font(.caption) }
            Section { ProgressView("资料完整度 \(profile.completion)%", value: Double(profile.completion), total: 100) }
        }.navigationTitle("编辑资料").toolbar { ToolbarItem(placement: .confirmationAction) { Button("保存") { profile.name = String(profile.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80)); if store.update({ $0.profile = profile }) { dismiss() } }.disabled(importing || profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("saveProfile") } }
            .onChange(of: photo) { _, value in guard let value else { return }; importing = true; Task { @MainActor in defer { importing = false; photo = nil }; do { guard let data = try await value.loadTransferable(type: Data.self), let image = UIImage(data: data) else { throw MosaicError.invalidAttachment }; profile.avatar = try store.importImage(image) } catch { store.message = error.localizedDescription } } }
    }
}

struct OverviewView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var boards = false
    let capture: (MosaicNote, CaptureEntry) -> Void
    private let calendar = Calendar.current
    private var monthly: [(date: Date, count: Int)] {
        let now = calendar.date(from: calendar.dateComponents([.year,.month], from: .now))!
        let dates = boards ? store.archive.visibleBoards.map(\.createdAt) : store.archive.notes.map(\.createdAt)
        return (-5...0).map { offset in let month = calendar.date(byAdding: .month, value: offset, to: now)!; return (month, dates.filter { calendar.isDate($0, equalTo: month, toGranularity: .month) }.count) }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack { stat("记录", count: store.archive.notes.count, selected: !boards) { boards = false }; stat("灵感板", count: store.archive.visibleBoards.count, selected: boards) { boards = true } }
                VStack(alignment: .leading) {
                    Text(boards ? "每月新建灵感板" : "每月记录趋势").font(.headline); Text("最近 6 个月 · 实际保存数据").font(.caption).foregroundStyle(.secondary)
                    Chart(Array(monthly.enumerated()), id: \.offset) { _, item in BarMark(x: .value("月份", item.date, unit: .month), y: .value("数量", item.count)).foregroundStyle(MosaicTheme.secondary) }.frame(height: 180).chartXAxis { AxisMarks(values: .stride(by: .month)) { AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
                }.padding(18).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24))
                if boards {
                    VStack(alignment: .leading, spacing: 14) { Text("灵感板中的记录").font(.headline); ForEach(store.archive.visibleBoards) { board in HStack { Text(board.title).lineLimit(1); Spacer(); Text("\(board.cards.filter { c in store.archive.notes.contains { $0.id == c.noteID } }.count)").monospacedDigit() } }; if store.archive.visibleBoards.isEmpty { Text("还没有灵感板").foregroundStyle(.secondary) } }.padding(18).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24))
                    NavigationLink("查看我的灵感板") { BoardsView(capture: capture) }.buttonStyle(MosaicButtonStyle())
                } else {
                    activity
                    NavigationLink("查看全部记录") { LibraryView(capture: capture) }.buttonStyle(MosaicButtonStyle())
                }
            }.padding(20)
        }.navigationTitle("记录概览").background(MosaicTheme.canvas)
    }
    private func stat(_ text: String, count: Int, selected: Bool, action: @escaping () -> Void) -> some View { Button(action: action) { VStack(alignment: .leading, spacing: 6) { Text(text).font(.headline); Text("\(count)").font(.largeTitle.bold()) }.frame(maxWidth: .infinity, alignment: .leading).padding(20).background(selected ? MosaicTheme.line : MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24)) }.buttonStyle(.plain) }
    private var activity: some View {
        let first = calendar.date(from: calendar.dateComponents([.year,.month], from: .now))!
        let offset = (calendar.component(.weekday, from: first) + 5) % 7
        let days = calendar.range(of: .day, in: .month, for: first)!.count
        return VStack(alignment: .leading, spacing: 14) {
            Text("每日记录活动 · \(first.formatted(.dateTime.year().month()))").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7)) {
                ForEach(Array(["一","二","三","四","五","六","日"].enumerated()), id: \.offset) { _,day in Text(day).font(.caption) }
                ForEach(0..<(offset + days), id: \.self) { index in
                    if index < offset { Color.clear.frame(height: 32) }
                    else { let date = calendar.date(byAdding: .day, value: index - offset, to: first)!; let count = store.archive.notes.filter { calendar.isDate($0.createdAt, inSameDayAs: date) }.count
                        Text("\(index-offset+1)").font(.caption).frame(maxWidth: .infinity, minHeight: 32).background(Color.gray.opacity(count == 0 ? 0.08 : min(0.65, 0.15 + Double(count) * 0.12)), in: RoundedRectangle(cornerRadius: 7)).accessibilityLabel("\(index-offset+1)日，\(count)条记录")
                    }
                }
            }; Text("颜色越深，当日记录越多").font(.caption2).foregroundStyle(.secondary)
        }.padding(18).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24))
    }
}

struct TagManagementView: View {
    let capture: (MosaicNote, CaptureEntry) -> Void
    @State private var linkedTag: String?
    @State private var pendingCapture: CaptureSession?
    @EnvironmentObject private var store: MosaicStore
    @State private var query = ""
    @State private var mostUsed = false
    @State private var editing: String?
    @State private var name = ""
    @State private var prompt = false
    @State private var deleting = false
    private var tags: [String] { let tags = store.archive.allTags.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }; return mostUsed ? tags.sorted { count($0) > count($1) } : tags }
    private func count(_ tag: String) -> Int { store.archive.notes.filter { $0.tags.contains(tag) }.count }
    var body: some View {
        List {
            Section { HStack { Text("\(store.archive.allTags.count) 个标签"); Spacer(); Text("\(store.archive.notes.reduce(0) { $0 + $1.tags.count }) 次记录关联") }.font(.caption); Toggle("按使用次数排序", isOn: $mostUsed) }
            Section("全部标签 · 编辑时可拖动排序") {
                ForEach(tags, id: \.self) { tag in Button { editing = tag; name = tag; prompt = true } label: { HStack { Text(tag); Spacer(); Text("\(count(tag)) 条记录").font(.caption).foregroundStyle(.secondary) } }.contextMenu { Button("查看关联记录") { linkedTag = tag }; Button("重命名") { editing = tag; name = tag; prompt = true } }.swipeActions { Button("移除", role: .destructive) { editing = tag; deleting = true } } }
                    .onMove { from,to in var order = tags; order.move(fromOffsets: from, toOffset: to); store.update { $0.customTags = MosaicNote.normalizedTags(order + $0.allTags) }; mostUsed = false }
                Button("添加标签") { editing = nil; name = ""; prompt = true }
            }
        }.sheet(isPresented: Binding(get: { linkedTag != nil }, set: { if !$0 { linkedTag = nil } }), onDismiss: { if let pendingCapture { self.pendingCapture = nil; capture(pendingCapture.note, pendingCapture.entry) } }) { NavigationStack { List(store.archive.notes.filter { $0.tags.contains(linkedTag ?? "") }) { note in NavigationLink { MosaicNoteDetailView(noteID: note.id, capture: { value, entry in pendingCapture = CaptureSession(note: value, entry: entry); linkedTag = nil }) } label: { Text(note.title) } }.navigationTitle(linkedTag ?? "关联记录").toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { linkedTag = nil } } } } }.searchable(text: $query, prompt: "搜索标签").navigationTitle("标签管理").toolbar { EditButton() }
            .alert(editing == nil ? "添加标签" : "重命名标签", isPresented: $prompt) { TextField("标签名称", text: $name); Button("保存") { if let value = MosaicNote.normalizedTags([name]).first { store.update { if let editing { $0.renameTag(editing, to: value) } else { $0.customTags = MosaicNote.normalizedTags(($0.customTags ?? []) + [value]) } } } }; Button("取消", role: .cancel) {} } message: { Text("同名标签会合并，记录内容会保留。") }
            .alert("移除此标签？", isPresented: $deleting) { Button("移除标签", role: .destructive) { if let editing { store.update { $0.renameTag(editing, to: nil) } } }; Button("取消", role: .cancel) {} } message: { Text("从记录上移除标签，记录内容不会删除。") }
    }
}

struct TrashView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var query = ""
    @State private var days = 30
    @State private var selected = Set<UUID>()
    @State private var selecting = false
    @State private var deleting = false
    private var notes: [MosaicNote] { (store.archive.trash ?? []).filter { (query.isEmpty || ($0.title + $0.tags.joined(separator: " ")).localizedCaseInsensitiveContains(query)) && Date().timeIntervalSince($0.deletedAt ?? .now) < Double(days) * 86400 }.sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) } }
    var body: some View {
        List {
            Section { Text("删除后保留 30 天，到期后在下次打开 App 时清除。").font(.caption); Picker("时间", selection: $days) { Text("全部").tag(30); Text("最近一天").tag(1); Text("最近一周").tag(7) }.pickerStyle(.segmented) }
            ForEach(notes) { note in HStack {
                if selecting { Button { if selected.contains(note.id) { selected.remove(note.id) } else { selected.insert(note.id) } } label: { Image(systemName: selected.contains(note.id) ? "checkmark.circle.fill" : "circle") } }
                VStack(alignment: .leading, spacing: 6) { Text(note.title).lineLimit(3); Text("剩余 \(max(0,30-Int(Date().timeIntervalSince(note.deletedAt ?? .now)/86400))) 天").font(.caption).foregroundStyle(.secondary) }
                Spacer()
                if !selecting { Button("恢复") { store.update { $0.restoreNote(note.id) } }.buttonStyle(.borderless) }
            }.contextMenu { Button("恢复记录") { store.update { $0.restoreNote(note.id) } }; Button("永久删除", role: .destructive) { selected = [note.id]; deleting = true } } }
            if notes.isEmpty { Text("最近删除为空").foregroundStyle(.secondary) }
        }.navigationTitle("最近删除").searchable(text: $query, prompt: "搜索已删除记录")
            .toolbar { Button(selecting ? "完成" : "选择") { selecting.toggle(); selected = [] } }
            .safeAreaInset(edge: .bottom) { if selecting { HStack { Button("恢复所选 (\(selected.count))") { store.update { for id in selected { $0.restoreNote(id) } }; selected = [] }; Spacer(); Button("永久删除", role: .destructive) { deleting = true } }.padding().background(.regularMaterial).disabled(selected.isEmpty) } }
            .alert("永久删除 \(selected.count) 条记录？", isPresented: $deleting) { Button("永久删除", role: .destructive) { for id in selected { store.permanentlyDelete(id) }; selected = [] }; Button("取消", role: .cancel) {} } message: { Text("此操作无法撤销，相关素材与灵感板连接也会移除。") }
    }
}

struct MosaicBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
struct DataPrivacyView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var exporting = false
    @State private var importing = false
    @State private var document: MosaicBackupDocument?
    @State private var backupData: Data?
    @State private var confirmImport = false
    var body: some View {
        List {
            Section("备份与同步") {
                Label("云同步 · 待接入", systemImage: "icloud.slash")
                Text("当前没有账号服务器或云端副本。记录、素材、灵感板和个人资料只保存在此设备。").font(.caption).foregroundStyle(.secondary)
                Button("导出本地备份") { do { document = MosaicBackupDocument(data: try store.repository.backup(store.archive)); exporting = true } catch { store.message = "备份导出失败。\n\(error.localizedDescription)" } }.accessibilityIdentifier("exportBackup")
                Button("导入本地备份") { importing = true }
                Text("备份包括记录、草稿、素材、灵感板、标签、资料和最近删除。iOS 与浏览器目前各用自己的备份格式，尚不支持互相导入。").font(.caption).foregroundStyle(.secondary)
            }
            Section("本地处理") { Text("图片文字识别在设备上进行。AI 关联是按共同标签匹配的本地演示，没有连接 AI 服务。"); Text("删除的记录可在 30 天内恢复。卸载 App 会移除本机数据，建议先导出备份。").font(.caption) }
        }.navigationTitle("数据与隐私")
            .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "thought-mosaic-ios-\(Date().formatted(.iso8601.year().month().day()))") { result in if case .failure(let error) = result { store.message = error.localizedDescription } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in do { let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }; if (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) > 100 * 1024 * 1024 { throw MosaicError.invalidAttachment }; backupData = try Data(contentsOf: url); confirmImport = true } catch { store.message = error.localizedDescription } }
            .alert("导入为独立副本？", isPresented: $confirmImport) { Button("导入") { if let backupData, store.importBackup(backupData) { store.message = "备份已导入，原有记录保持不变。" }; backupData = nil }; Button("取消", role: .cancel) { backupData = nil } } message: { Text("不会覆盖现有记录或草稿；备份中的草稿恢复为独立记录。已设置的个人资料继续保留，最多支持 100 MB。") }
    }
}
