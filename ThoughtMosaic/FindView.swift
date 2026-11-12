import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var filter = MosaicNoteFilter()
    @AppStorage("findUsesList") private var listLayout = false
    @State private var tagOverview = true
    @State private var showGuide = false
    @State private var showEntryLab = false
    @State private var pendingCapture: CaptureSession?
    @State private var tagging: MosaicNote?
    @State private var deletingNote: MosaicNote?
    @State private var boarding: MosaicNote?
    let capture: (MosaicNote, CaptureEntry) -> Void
    private var notes: [MosaicNote] { store.archive.notes.filter(filter.matches) }
    private var tags: [String] { MosaicNote.normalizedTags(store.archive.notes.flatMap(\.tags)) }
    private var showingTags: Bool {
        tagOverview && !listLayout && filter.query.isEmpty && filter.tag == nil && !filter.favoritesOnly && filter.category == nil && filter.since == nil && !tags.isEmpty
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                searchBar
                tagBar
                if let draft = store.archive.draft {
                    Button { capture(draft, .direct) } label: { Label("继续草稿 · \(draft.title)", systemImage: "doc.text").font(.subheadline).lineLimit(1) }
                        .accessibilityIdentifier("resumeDraft")
                }
                if filter.favoritesOnly { Label("仅显示收藏", systemImage: "star.fill").font(.caption) }
                if showingTags {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(tags, id: \.self) { tag in
                            Button { filter.tag = tag; tagOverview = false } label: {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack(alignment: .bottom, spacing: 6) {
                                        RoundedRectangle(cornerRadius: 16).fill(MosaicTheme.line).frame(height: 92)
                                        RoundedRectangle(cornerRadius: 16).fill(MosaicTheme.subtle).frame(height: 64)
                                    }
                                    Text(tag).font(.subheadline.weight(.medium))
                                    Text("\(store.archive.notes.filter { $0.tags.contains(tag) }.count) 条记录").font(.caption)
                                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24))
                            }.buttonStyle(.plain).accessibilityIdentifier("tag-group-\(tag)")
                        }
                    }
                    Button("查看全部 \(store.archive.notes.count) 条记录") { tagOverview = false }
                        .buttonStyle(MosaicButtonStyle()).accessibilityIdentifier("showAllRecords")
                } else if notes.isEmpty {
                    ContentUnavailableView("没有找到记录", systemImage: "magnifyingglass", description: Text("试试其他文字或筛选条件，也可以先新增一条。"))
                } else if listLayout {
                    LazyVStack(spacing: 10) { ForEach(notes) { note in noteLink(note, row: true) } }
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(0..<2) { column in
                            LazyVStack(spacing: 12) {
                                ForEach(Array(notes.enumerated()).filter { $0.offset % 2 == column }.map(\.element)) { note in noteLink(note, row: false) }
                            }.frame(maxWidth: .infinity)
                        }
                    }
                }
                Divider().padding(.top)
                Button("快捷唤醒体验 · A1 / A2 / B / C") { showEntryLab = true }.accessibilityIdentifier("entryLab")
                HStack {
                    Button("快捷入口说明") { showGuide = true }
                    Spacer()
                    Button("导入截图") { capture(MosaicNote(), .screenshot) }
                }.font(.subheadline)
                Button("体验 Figma 示例") {
                    capture(MosaicNote(text: "两个人的手势很自然，想用在下一张人物画里。", tags: ["街头观察", "绘画参考"], attachments: [.init(kind: .sample, filename: "")]), .sample)
                }.font(.subheadline).accessibilityIdentifier("sampleFlow")
            }.padding(20).frame(maxWidth: 650).frame(maxWidth: .infinity)
        }.background(MosaicTheme.canvas)
            .navigationTitle("查找").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { capture(MosaicNote(), .direct) } label: { Image(systemName: "plus") }
                        .accessibilityLabel("新建记录").accessibilityIdentifier("newNote")
                }
            }
            .navigationDestination(for: UUID.self) { id in MosaicNoteDetailView(noteID: id, capture: capture) }
            .alert("移到最近删除？", isPresented: Binding(get: { deletingNote != nil }, set: { if !$0 { deletingNote = nil } })) { Button("删除记录", role: .destructive) { if let deletingNote { store.update { $0.trashNote(deletingNote.id) } }; deletingNote = nil }; Button("取消", role: .cancel) { deletingNote = nil } } message: { Text("30 天内可以恢复。") }
            .sheet(item: $boarding) { AddToBoardSheet(note: $0) }
            .sheet(item: $tagging) { note in TagSheet(selected: note.tags, recent: store.archive.recentTags) { store.tags($0, for: note) } }
            .sheet(isPresented: $showGuide) { ShortcutGuideView() }
            .sheet(isPresented: $showEntryLab, onDismiss: {
                if let pending = pendingCapture { pendingCapture = nil; capture(pending.note, pending.entry) }
            }) {
                EntryLabView { note, entry in pendingCapture = CaptureSession(note: note, entry: entry); showEntryLab = false }
            }
            .onChange(of: store.archive.notes.count) { _, _ in tagOverview = false }
    }
    private var searchBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image("FindIconSearch1")
                TextField("搜索想法或标签", text: $filter.query).submitLabel(.search).accessibilityIdentifier("findSearch")
                if !filter.query.isEmpty { Button { filter.query = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("清除搜索") }
            }.padding(.horizontal, 14).frame(minHeight: 48).background(MosaicTheme.material, in: Capsule())
            Menu {
                Toggle("只看收藏", isOn: $filter.favoritesOnly)
                Picker("分类", selection: $filter.category) {
                    Text("全部分类").tag(Optional<MosaicCategory>.none)
                    ForEach(MosaicCategory.allCases) { Text($0.title).tag(Optional($0)) }
                }
                Button("最近 7 天") { filter.since = Calendar.current.date(byAdding: .day, value: -7, to: .now) }
                Button("清除筛选") { filter = MosaicNoteFilter(); tagOverview = false }
            } label: { Image("FindIconFilter").frame(width: 44, height: 44) }
                .accessibilityLabel("筛选记录").accessibilityIdentifier("findFilter")
        }
    }
    private var tagBar: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button { filter.tag = nil; tagOverview = true } label: { TagChip(text: "全部", selected: filter.tag == nil) }
                    ForEach(tags, id: \.self) { tag in
                        Button { filter.tag = tag; tagOverview = false } label: { TagChip(text: tag, selected: filter.tag == tag) }
                    }
                }.buttonStyle(.plain)
            }
            Button { listLayout = false; tagOverview = false } label: { Image("FindIconGrid").frame(width: 44, height: 44) }
                .background(!listLayout ? MosaicTheme.subtle : .clear, in: Circle()).accessibilityLabel("瀑布流视图").accessibilityIdentifier("findGrid")
            Button { listLayout = true; tagOverview = false } label: { Image("FindIconList").frame(width: 44, height: 44) }
                .background(listLayout ? MosaicTheme.subtle : .clear, in: Circle()).accessibilityLabel("列表视图").accessibilityIdentifier("findList")
        }
    }
    private func noteLink(_ note: MosaicNote, row: Bool) -> some View {
        NavigationLink(value: note.id) { MosaicNoteCard(note: note, row: row) }
            .buttonStyle(.plain).accessibilityIdentifier("note-\(note.id)")
            .contextMenu {
                Button { tagging = note } label: { Label("修改标签", image: "ActionIconTag") }
                Button { store.favorite(note) } label: { Label(note.isFavorite == true ? "取消收藏" : "收藏记录", image: "ActionIconStar") }
                Button("加入灵感板") { boarding = note }
                Button("删除记录", role: .destructive) { deletingNote = note }
                Button("编辑记录") { capture(note, .direct) }
            }
    }
}

struct MosaicNoteCard: View {
    @EnvironmentObject private var store: MosaicStore
    let note: MosaicNote
    var row = false
    var body: some View {
        Group {
            if row { HStack(spacing: 12) { preview.frame(width: 88, height: 78).clipped(); copy } }
            else { VStack(alignment: .leading, spacing: 12) { if !note.attachments.isEmpty { preview.frame(height: 124).clipped() }; copy } }
        }.padding(row ? 8 : 14).frame(maxWidth: .infinity, alignment: .leading)
            .background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: row ? 24 : 16)).foregroundStyle(MosaicTheme.ink)
    }
    private var copy: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(note.title).font(.subheadline.weight(.medium)).lineLimit(row ? 2 : 6)
            if !note.tags.isEmpty { Text(note.tags.map { "#\($0)" }.joined(separator: " ")).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
            HStack {
                Text(note.createdAt, format: .dateTime.month().day()).font(.caption2)
                if note.isFavorite == true { Image(systemName: "star.fill").font(.caption).accessibilityLabel("已收藏") }
            }.foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    @ViewBuilder private var preview: some View {
        if let attachment = note.attachments.first(where: { $0.kind == .photo || $0.kind == .screenshot || $0.kind == .drawing }), let url = store.repository.mediaURL(for: attachment) {
            AttachmentImage(url: url, label: attachment.label)
        } else if note.attachments.contains(where: { $0.kind == .sample }) { SampleMaterialView() }
        else {
            RoundedRectangle(cornerRadius: 16).fill(MosaicTheme.line)
                .overlay(Image(systemName: note.attachments.contains { $0.kind == .audio } ? "waveform" : "text.alignleft").foregroundStyle(.secondary))
        }
    }
}

struct MosaicNoteDetailView: View {
    @EnvironmentObject private var store: MosaicStore
    @StateObject private var audio = AudioService()
    @Environment(\.dismiss) private var dismiss
    @State private var deleting = false
    @State private var addingToBoard = false
    let noteID: UUID
    let capture: (MosaicNote, CaptureEntry) -> Void
    private var note: MosaicNote? { store.archive.notes.first { $0.id == noteID } }
    var body: some View {
        Group {
            if let note {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        ForEach(note.attachments) { attachment in
                            if attachment.kind == .sample { SampleMaterialView() }
                            else if attachment.kind == .audio, let url = store.repository.mediaURL(for: attachment) {
                                Button(audio.playingID == attachment.id ? "停止播放" : "播放语音") {
                                    do { try audio.play(attachment, at: url) } catch { store.message = error.localizedDescription }
                                }.buttonStyle(MosaicButtonStyle())
                            } else if attachment.kind == .file, let url = store.repository.mediaURL(for: attachment) { ShareLink(item: url) { Label(attachment.label, systemImage: "doc") } } else if let url = store.repository.mediaURL(for: attachment) { AttachmentImage(url: url, label: attachment.label) }
                        }
                        HStack(alignment: .top) {
                            Text(note.title.components(separatedBy: .newlines).first ?? note.title).font(.title2.bold()).frame(maxWidth: .infinity, alignment: .leading)
                            Button("编辑") { capture(note, .direct) }.buttonStyle(.bordered).accessibilityIdentifier("editRecord")
                        }
                        StructuredNoteContent(note: note)
                        Button("加入灵感板") { addingToBoard = true }.buttonStyle(MosaicButtonStyle()).accessibilityIdentifier("addToBoard")
                        Button("删除记录", role: .destructive) { deleting = true }
                        TagFlow { ForEach(note.tags, id: \.self) { TagChip(text: $0) } }
                        Text(note.resolvedCategory.title).font(.subheadline).foregroundStyle(.secondary)
                        Text(note.createdAt, format: .dateTime.year().month().day().hour().minute()).font(.caption).foregroundStyle(.secondary)
                    }.padding(20).frame(maxWidth: 650).frame(maxWidth: .infinity)
                }.toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button { store.favorite(note) } label: { Image("ActionIconStar").padding(4).background(note.isFavorite == true ? MosaicTheme.line : .clear, in: Circle()) }
                            .accessibilityLabel(note.isFavorite == true ? "取消收藏" : "收藏记录").accessibilityIdentifier("favoriteRecord")
                    }
                }
            } else { ContentUnavailableView("记录已移除", systemImage: "doc") }
        }.alert("移到最近删除？", isPresented: $deleting) { Button("删除记录", role: .destructive) { if store.update({ $0.trashNote(noteID) }) { dismiss() } }; Button("取消", role: .cancel) {} } message: { Text("30 天内可以恢复。") }.sheet(isPresented: $addingToBoard) { if let note { AddToBoardSheet(note: note) } }.navigationTitle("记录详情").navigationBarTitleDisplayMode(.inline).background(MosaicTheme.canvas).onDisappear { audio.stopPlayback() }
    }
}
