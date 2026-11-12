import SwiftUI

struct BoardsView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var query = ""
    @State private var creating = false
    let capture: (MosaicNote, CaptureEntry) -> Void
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TextField("搜索灵感板", text: $query).padding(14).background(MosaicTheme.material, in: Capsule()).accessibilityIdentifier("boardSearch")
                ForEach(store.archive.visibleBoards.filter { query.isEmpty || ($0.title + $0.detail).localizedCaseInsensitiveContains(query) }) { board in
                    NavigationLink { BoardCanvasView(boardID: board.id, capture: capture) } label: {
                        HStack(spacing: 16) {
                            Image("BoardsFolderEditablePaths").resizable().scaledToFit().frame(width: 64, height: 64)
                            VStack(alignment: .leading, spacing: 8) { Text(board.title).font(.headline); Text("\(board.cards.filter { c in store.archive.notes.contains { $0.id == c.noteID } }.count) 条记录").font(.caption).foregroundStyle(.secondary) }
                            Spacer(); Image(systemName: "chevron.right").font(.caption)
                        }.padding(20).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24))
                    }.buttonStyle(.plain)
                }
                if store.archive.visibleBoards.isEmpty { ContentUnavailableView("把想法放在一起", systemImage: "square.grid.2x2", description: Text("创建灵感板，将已有记录导入画布并连接起来。")) }
                Button("创建灵感板") { creating = true }.buttonStyle(MosaicButtonStyle(primary: true)).accessibilityIdentifier("createBoard")
            }.padding(20).frame(maxWidth: 650).frame(maxWidth: .infinity)
        }.navigationTitle("灵感板").background(MosaicTheme.canvas)
            .sheet(isPresented: $creating) { BoardForm(board: MosaicBoard(title: "")) { board in store.update { $0.saveBoard(board) } } }
    }
}
struct BoardForm: View {
    @Environment(\.dismiss) private var dismiss
    @State var board: MosaicBoard
    let save: (MosaicBoard) -> Bool
    var body: some View {
        NavigationStack {
            Form { TextField("灵感板名称", text: $board.title).accessibilityIdentifier("boardTitle"); TextField("简介（可选）", text: $board.detail, axis: .vertical).lineLimit(3...5) }
                .navigationTitle("灵感板信息").toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("保存") { board.title = board.title.trimmingCharacters(in: .whitespacesAndNewlines); if save(board) { dismiss() } }.disabled(board.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("saveBoard") }
                }
        }
    }
}
struct AddToBoardSheet: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    let note: MosaicNote
    @State private var name = ""
    var body: some View {
        NavigationStack { List {
            Section("选择灵感板") {
                ForEach(store.archive.visibleBoards) { board in Button {
                    var next = board; next.add(note.id); if store.update({ $0.saveBoard(next) }) { dismiss() }
                } label: { HStack { Text(board.title); Spacer(); if board.cards.contains(where: { $0.noteID == note.id }) { Image(systemName: "checkmark") } } } }
            }
            Section("新建并加入") { TextField("灵感板名称", text: $name); Button("创建并加入") { var board = MosaicBoard(title: name.trimmingCharacters(in: .whitespacesAndNewlines)); board.add(note.id); if store.update({ $0.saveBoard(board) }) { dismiss() } }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
        }.navigationTitle("加入灵感板").toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } } }
    }
}

struct BoardCanvasView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @State private var panel: Panel?
    @State private var deleting = false
    @State private var noteText = ""
    @State private var source: UUID?
    @State private var target: UUID?
    @State private var reason = ""
    let boardID: UUID
    let capture: (MosaicNote, CaptureEntry) -> Void
    enum Panel: String, Identifiable { case edit, records, links, demo, quick; var id: String { rawValue } }
    private var board: MosaicBoard? { store.archive.boards?.first { $0.id == boardID } }
    private func note(_ id: UUID) -> MosaicNote? { store.archive.notes.first { $0.id == id } }
    var body: some View {
        Group {
            if let board {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(board.title).font(.title2.bold()); if !board.detail.isEmpty { Text(board.detail).font(.body) }
                        Text("\(board.cards.filter { note($0.noteID) != nil }.count) 条记录 · 创建于 \(board.createdAt.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(18).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24)).padding()
                    ScrollView([.horizontal, .vertical]) {
                        ZStack(alignment: .topLeading) {
                            ForEach(board.connections) { link in
                                if note(link.from) != nil, note(link.to) != nil, let a = board.cards.first(where: { $0.noteID == link.from }), let b = board.cards.first(where: { $0.noteID == link.to }) {
                                    Path { path in path.move(to: CGPoint(x: a.x, y: a.y)); path.addLine(to: CGPoint(x: b.x, y: b.y)) }.stroke(.gray, style: StrokeStyle(lineWidth: 1.5, dash: link.isDemo ? [5, 4] : []))
                                }
                            }
                            ForEach(board.cards) { card in
                                if let value = note(card.noteID) {
                                    BoardDraggableCard(card: card, note: value, move: { x,y in change { value in if let index = value.cards.firstIndex(where: { $0.id == card.id }) { value.cards[index].x = x; value.cards[index].y = y } } })
                                        .contextMenu {
                                            Button("打开记录") { capture(value, .direct) }
                                            Button("从灵感板移除", role: .destructive) { change { $0.cards.removeAll { $0.id == card.id }; $0.connections.removeAll { $0.from == card.noteID || $0.to == card.noteID } } }
                                        }
                                }
                            }
                        }.frame(width: 900, height: max(680, Double((board.cards.count / 3) + 2) * 180))
                    }.accessibilityIdentifier("boardCanvas")
                    Text("拖动卡片调整位置；长按卡片可编辑或移除。向两侧滑动查看画布。").font(.caption2).foregroundStyle(.secondary).padding(.horizontal)
                    HStack {
                        Button("导入记录") { panel = .records }.accessibilityIdentifier("importBoardRecords")
                        Spacer(); Button("AI 关联·演示") { panel = .demo }.accessibilityIdentifier("demoLinks")
                        Spacer(); Button { panel = .quick } label: { Image(systemName: "plus") }.accessibilityLabel("添加文字卡片")
                    }.padding().background(.regularMaterial)
                }.navigationTitle(board.title).navigationBarTitleDisplayMode(.inline).toolbar {
                    ToolbarItem(placement: .confirmationAction) { Menu { Button("编辑信息") { panel = .edit }; Button("管理关联") { panel = .links }; Button("删除灵感板", role: .destructive) { deleting = true } } label: { Image(systemName: "ellipsis") } }
                }
            } else { ContentUnavailableView("灵感板已移除", systemImage: "square.grid.2x2") }
        }.background(MosaicTheme.canvas)
            .alert("删除灵感板？", isPresented: $deleting) { Button("删除", role: .destructive) { if store.update({ $0.boards?.removeAll { $0.id == boardID } }) { dismiss() } }; Button("取消", role: .cancel) {} } message: { Text("板中的原始记录会继续保留。") }
            .sheet(item: $panel) { panel in
                if let board {
                    switch panel {
                    case .edit: BoardForm(board: board) { value in store.update { $0.saveBoard(value) } }
                    case .records: panelShell("导入记录") { List(store.archive.notes) { value in Button { change { $0.add(value.id) } } label: { HStack { Text(value.title).lineLimit(2); Spacer(); if board.cards.contains(where: { $0.noteID == value.id }) { Image(systemName: "checkmark") } } } } }
                    case .demo: panelShell("AI 关联 · 本地演示") {
                        List {
                            Section { Text("这是按共同标签匹配的本地演示，没有连接 AI 服务。你可以查看原因，逐条决定是否加入关联。") }
                            let suggestions = board.demoSuggestions(notes: store.archive.notes)
                            if suggestions.isEmpty { Text("没有新的共同标签关联。给两条记录添加相同标签后再试，或在“管理关联”中手动连接。") }
                            ForEach(suggestions) { link in VStack(alignment: .leading, spacing: 10) { Text("\(note(link.from)?.title ?? "") ↔ \(note(link.to)?.title ?? "")").lineLimit(3); Text(link.reason).font(.caption); Button("采用这条关联") { change { $0.connections.append(link) } } } }
                        }
                    }
                    case .links: panelShell("管理关联") { List {
                        Section("新建手动关联") {
                            Picker("起点", selection: $source) { Text("选择记录").tag(Optional<UUID>.none); ForEach(board.cards) { card in if let value = note(card.noteID) { Text(value.title).tag(Optional(value.id)) } } }
                            Picker("终点", selection: $target) { Text("选择记录").tag(Optional<UUID>.none); ForEach(board.cards) { card in if let value = note(card.noteID) { Text(value.title).tag(Optional(value.id)) } } }
                            TextField("关联原因（可选）", text: $reason)
                            Button("建立关联") { if let source, let target { change { value in if !value.connections.contains(where: { ($0.from == source && $0.to == target) || ($0.from == target && $0.to == source) }) { value.connections.append(.init(from: source, to: target, reason: reason)) } }; reason = "" } }.disabled(source == nil || target == nil || source == target)
                        }
                        Section("已有连接") { ForEach(board.connections) { link in VStack(alignment: .leading) { Text("\(note(link.from)?.title ?? "已删除的记录") ↔ \(note(link.to)?.title ?? "已删除的记录")").lineLimit(3); Text((link.isDemo ? "演示 · " : "手动 · ") + link.reason).font(.caption); Button("移除关联", role: .destructive) { change { $0.connections.removeAll { $0.id == link.id } } } } } }
                    } }
                    case .quick: panelShell("添加文字卡片") { Form { TextField("写下一个想法", text: $noteText, axis: .vertical).lineLimit(4...8); Button("保存到灵感板") { let value = MosaicNote(text: noteText); if store.update({ archive in try archive.save(value); var next = board; next.add(value.id); archive.saveBoard(next) }) { noteText = ""; self.panel = nil } }.disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) } }
                    }
                }
            }
    }
    private func change(_ edit: (inout MosaicBoard) -> Void) { guard var next = board else { return }; edit(&next); store.update { $0.saveBoard(next) } }
    private func panelShell<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View { NavigationStack { content().navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { panel = nil } } } } }
}
private struct BoardDraggableCard: View {
    let card: MosaicBoardCard
    let note: MosaicNote
    let move: (Double, Double) -> Void
    @GestureState private var offset = CGSize.zero
    var body: some View {
        MosaicNoteCard(note: note, row: false).frame(width: 180, height: 150).clipped().background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 16))
            .position(x: card.x + offset.width, y: card.y + offset.height)
            .gesture(DragGesture(minimumDistance: 8).updating($offset) { value, state, _ in state = value.translation }.onEnded { value in move(min(795,max(95,card.x + value.translation.width)),max(85,card.y + value.translation.height)) })
            .accessibilityElement(children: .combine).accessibilityLabel("画布卡片：\(note.title)")
    }
}
