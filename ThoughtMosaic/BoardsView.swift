import SwiftUI
import UniformTypeIdentifiers

struct BoardsView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var query = ""
    @State private var searching = false
    @State private var creating = false
    let capture: (MosaicNote, CaptureEntry) -> Void
    var openProfile: (() -> Void)? = nil
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                HStack {
                    Text("My inspiration boards").font(MosaicFont.page)
                    Spacer()
                    Button { searching.toggle(); if !searching { query = "" } } label: { Image("BoardsIconSearch1").frame(width: 44,height: 44) }.accessibilityLabel(searching ? "Close board search" : "Search boards")
                    if let openProfile { Button(action: openProfile) { Image("ProfileIconUser2").frame(width: 38,height: 38).background(MosaicTheme.material,in: Circle()) }.accessibilityLabel("Profile") }
                }
                if searching { TextField("Search boards", text: $query).padding(14).background(MosaicTheme.material,in: Capsule()).accessibilityIdentifier("boardSearch") }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .center, spacing: 16) {
                    ForEach(store.archive.visibleBoards.filter { query.isEmpty || ($0.title + $0.detail).localizedCaseInsensitiveContains(query) }) { board in
                        NavigationLink { BoardCanvasView(boardID: board.id, capture: capture) } label: {
                            VStack(spacing: 4) {
                                Image("BoardsFolderEditablePaths").resizable().scaledToFit().frame(height: 146)
                                Text(board.title).font(MosaicFont.label).multilineTextAlignment(.center).lineLimit(2).frame(height: 44,alignment: .top)
                            }
                        }.buttonStyle(.plain)
                    }
                    Button { creating = true } label: {
                        VStack(spacing: 22) { Image("BoardsIconPlus"); Text("New board").font(MosaicFont.label) }
                            .frame(maxWidth: .infinity).frame(height: 146)
                            .background(RoundedRectangle(cornerRadius: 24).strokeBorder(Color(white: 0.6),style: StrokeStyle(lineWidth: 1,dash: [5,4])))
                            .padding(.bottom, 48)
                    }.buttonStyle(.plain).accessibilityIdentifier("createBoard")
                }
            }.padding(.horizontal,20).padding(.top,18).padding(.bottom,20).frame(maxWidth:440).frame(maxWidth:.infinity)
        }.scrollDismissesKeyboard(.interactively).toolbar(.hidden,for:.navigationBar).background(MosaicTheme.canvas)
            .sheet(isPresented:$creating) { BoardForm(board:MosaicBoard(title:"")) { board in store.update { $0.saveBoard(board) } } }
    }
}
struct BoardForm: View {
    @Environment(\.dismiss) private var dismiss
    @State var board: MosaicBoard
    let save: (MosaicBoard) -> Bool
    var body: some View {
        NavigationStack {
            Form { TextField("Board name", text: $board.title).accessibilityIdentifier("boardTitle"); TextField("Bio (optional)", text: $board.detail, axis: .vertical).lineLimit(3...5) }
                .navigationTitle("Board details").toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { board.title = board.title.trimmingCharacters(in: .whitespacesAndNewlines); if save(board) { dismiss() } }.disabled(board.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("saveBoard") }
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
            Section("Choose a board") {
                ForEach(store.archive.visibleBoards) { board in Button {
                    var next = board; next.add(note.id); if store.update({ $0.saveBoard(next) }) { dismiss() }
                } label: { HStack { Text(board.title); Spacer(); if board.cards.contains(where: { $0.noteID == note.id }) { Image(systemName: "checkmark") } } } }
            }
            Section("Create and add") { TextField("Board name", text: $name); Button("Create and add") { var board = MosaicBoard(title: name.trimmingCharacters(in: .whitespacesAndNewlines)); board.add(note.id); if store.update({ $0.saveBoard(board) }) { dismiss() } }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
        }.navigationTitle("Add to board").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } } }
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
    @State private var importingFile = false
    @State private var openedRecord: UUID?
    let boardID: UUID
    let capture: (MosaicNote, CaptureEntry) -> Void
    enum Panel: String, Identifiable { case edit, records, links, demo, quick; var id: String { rawValue } }
    private var board: MosaicBoard? { store.archive.boards?.first { $0.id == boardID } }
    private func note(_ id: UUID) -> MosaicNote? { store.archive.notes.first { $0.id == id } }
    var body: some View {
        Group {
            if let board {
                ScrollView {
                    VStack(spacing:16) {
                        HStack {
                            Button { dismiss() } label:{Image("Wf2001456IconBack").frame(width:28,height:44)}.accessibilityLabel("Back")
                            Text(board.title).font(MosaicFont.body).lineLimit(1);Spacer()
                            Menu { Button("Edit board") {panel = .edit};Button("Manage links") {panel = .links};Button("Delete board",role:.destructive) {deleting=true} } label:{Image("Wf2001456IconMore").frame(width:24,height:44)}.accessibilityLabel("Board options")
                        }
                        VStack(alignment:.leading,spacing:8) {
                            Text(board.title).font(MosaicFont.panel)
                            if !board.detail.isEmpty {Text(board.detail).font(MosaicFont.body)}
                            Text("\(board.cards.filter { note($0.noteID) != nil }.count) items  |  Created \(board.createdAt.formatted(.dateTime.month(.abbreviated).day().year().locale(Locale(identifier:"en_US"))))").font(MosaicFont.meta)
                        }.padding(20).frame(maxWidth:.infinity,alignment:.leading).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:24))
                        ZStack(alignment:.topLeading) {
                            ForEach(board.connections) { link in
                                if note(link.from) != nil,note(link.to) != nil,let a=board.cards.first(where:{$0.noteID == link.from}),let b=board.cards.first(where:{$0.noteID == link.to}) {
                                    Path { p in p.move(to:CGPoint(x:min(a.x,234)+64,y:min(a.y,330)+47));p.addQuadCurve(to:CGPoint(x:min(b.x,234)+64,y:min(b.y,330)+47),control:CGPoint(x:181,y:210)) }.stroke(.gray,style:StrokeStyle(lineWidth:1,dash:[4,5]))
                                }
                            }
                            ForEach(board.cards) { card in
                                if let value=note(card.noteID) {
                                    BoardDraggableCard(card:card,note:value,open:{openedRecord=value.id},move:{x,y in change {b in if let i=b.cards.firstIndex(where:{$0.id == card.id}) {b.cards[i].x=x;b.cards[i].y=y} }})
                                        .contextMenu { Button("Remove from board",role:.destructive) {change {$0.cards.removeAll {$0.id == card.id};$0.connections.removeAll {$0.from == card.noteID || $0.to == card.noteID}}} }
                                }
                            }
                            canvasAction("Add post",icon:"Wf2001456IconAddPost",x:0,y:182) {panel = .records}
                            canvasAction("Upload file",icon:"Wf2001456IconUploadFile",x:200,y:208) {importingFile=true}
                            canvasAction("AI links",icon:"Wf2001456IconSpark",x:141,y:311) {panel = .demo}
                        }.frame(width:362,height:430).accessibilityIdentifier("boardCanvas")
                    }.padding(.horizontal,20).padding(.top,8).frame(maxWidth:402).frame(maxWidth:.infinity)
                }.toolbar(.hidden,for:.navigationBar).preference(key:WireframeChromeHiddenKey.self,value:true)
            } else { ContentUnavailableView("Board removed", systemImage: "square.grid.2x2") }
        }.background(MosaicTheme.canvas)
            .navigationDestination(item:$openedRecord) { id in MosaicNoteDetailView(noteID:id,capture:capture) }
            .fileImporter(isPresented:$importingFile,allowedContentTypes:[.pdf,.plainText]) { result in
                do { let url=try result.get();let scoped=url.startAccessingSecurityScopedResource();defer {if scoped {url.stopAccessingSecurityScopedResource()}};var a=try store.repository.importMedia(Data(contentsOf:url),kind:.file,extension:url.pathExtension);a.displayName=url.lastPathComponent;let n=MosaicNote(attachments:[a]);if store.save(n) {change {$0.add(n.id)}} } catch {store.message=error.localizedDescription}
            }
            .alert("Delete board？", isPresented: $deleting) { Button("Delete", role: .destructive) { if store.update({ $0.boards?.removeAll { $0.id == boardID } }) { dismiss() } }; Button("Cancel", role: .cancel) {} } message: { Text("Your original records will be kept.") }
            .sheet(item: $panel) { panel in
                if let board {
                    switch panel {
                    case .edit: BoardForm(board: board) { value in store.update { $0.saveBoard(value) } }
                    case .records: panelShell("Add post") { List(store.archive.notes) { value in Button { change { $0.add(value.id) } } label: { HStack { Text(value.title).lineLimit(2); Spacer(); if board.cards.contains(where: { $0.noteID == value.id }) { Image(systemName: "checkmark") } } } } }
                    case .demo: panelShell("AI links · Local demo") {
                        List {
                            Section { Text("This local demo matches shared tags. No AI service is connected. Review each suggestion before adding a link.") }
                            let suggestions = board.demoSuggestions(notes: store.archive.notes)
                            if suggestions.isEmpty { Text("No new links found. Add a shared tag to two records or connect them manually.") }
                            ForEach(suggestions) { link in VStack(alignment: .leading, spacing: 10) { Text("\(note(link.from)?.title ?? "") ↔ \(note(link.to)?.title ?? "")").lineLimit(3); Text(link.reason).font(.caption); Button("Use this link") { change { $0.connections.append(link) } } } }
                        }
                    }
                    case .links: panelShell("Manage links") { List {
                        Section("New connection") {
                            Picker("From", selection: $source) { Text("Choose a record").tag(Optional<UUID>.none); ForEach(board.cards) { card in if let value = note(card.noteID) { Text(value.title).tag(Optional(value.id)) } } }
                            Picker("To", selection: $target) { Text("Choose a record").tag(Optional<UUID>.none); ForEach(board.cards) { card in if let value = note(card.noteID) { Text(value.title).tag(Optional(value.id)) } } }
                            TextField("Reason (optional)", text: $reason)
                            Button("Connect") { if let source, let target { change { value in if !value.connections.contains(where: { ($0.from == source && $0.to == target) || ($0.from == target && $0.to == source) }) { value.connections.append(.init(from: source, to: target, reason: reason)) } }; reason = "" } }.disabled(source == nil || target == nil || source == target)
                        }
                        Section("Existing connections") { ForEach(board.connections) { link in VStack(alignment: .leading) { Text("\(note(link.from)?.title ?? "Deleted records") ↔ \(note(link.to)?.title ?? "Deleted records")").lineLimit(3); Text((link.isDemo ? "Demo · " : "Manual · ") + link.reason).font(.caption); Button("Remove link", role: .destructive) { change { $0.connections.removeAll { $0.id == link.id } } } } } }
                    } }
                    case .quick: panelShell("Add post") { Form { TextField("Write an idea", text: $noteText, axis: .vertical).lineLimit(4...8); Button("Save to board") { let value = MosaicNote(text: noteText); if store.update({ archive in try archive.save(value); var next = board; next.add(value.id); archive.saveBoard(next) }) { noteText = ""; self.panel = nil } }.disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) } }
                    }
                }
            }
    }
    private func canvasAction(_ title:String,icon:String,x:CGFloat,y:CGFloat,action:@escaping()->Void) -> some View {Button(action:action) {HStack(spacing:8) {Image(icon);Text(title).font(MosaicFont.label)}.padding(.horizontal,16).frame(height:47).background(MosaicTheme.material,in:Capsule())}.buttonStyle(.plain).offset(x:x,y:y)}
    private func change(_ edit: (inout MosaicBoard) -> Void) { guard var next = board else { return }; edit(&next); store.update { $0.saveBoard(next) } }
    private func panelShell<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View { NavigationStack { content().navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { panel = nil } } } } }
}
private struct BoardDraggableCard: View {
    let card: MosaicBoardCard
    let note: MosaicNote
    let open: () -> Void
    let move: (Double, Double) -> Void
    @GestureState private var offset = CGSize.zero
    var body: some View {
        RoundedRectangle(cornerRadius:16).fill(MosaicTheme.placeholder).frame(width:128,height:94)
            .overlay { if !note.attachments.contains(where:{$0.kind == .sample}) {Text(note.title).font(MosaicFont.meta).lineLimit(3).padding(10)} }
            .contentShape(RoundedRectangle(cornerRadius:16))
            .onTapGesture(perform:open)
            .offset(x:min(card.x,234)+offset.width,y:min(card.y,330)+offset.height)
            .gesture(DragGesture(minimumDistance:8).updating($offset) {v,state,_ in state=v.translation}.onEnded {v in move(min(234,max(0,min(card.x,234)+v.translation.width)),min(330,max(0,min(card.y,330)+v.translation.height)))})
            .accessibilityLabel(note.title).accessibilityAddTraits(.isButton).accessibilityAction { open() }

    }
}
