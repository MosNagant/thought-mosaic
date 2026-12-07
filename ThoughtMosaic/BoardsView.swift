import SwiftUI
import UniformTypeIdentifiers

struct BoardsView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var query = ""
    @State private var searching = false
    @State private var creating = false
    let capture: (MosaicNote, CaptureEntry) -> Void
    var openProfile: (() -> Void)? = nil
    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 600
            let contentWidth = min(geometry.size.width, wide ? 900 : 440)
            let columns = wide ? min(4, max(2, Int((contentWidth - 24) / 191))) : 2
            let compact = !wide && geometry.size.height < 700 && !typeSize.isAccessibilitySize
            let widthHeight = max(1, (contentWidth - 40 - CGFloat(columns - 1) * 12) / CGFloat(columns) / 175 * 146.203)
            let fittedHeight = max(80, (geometry.size.height - 94 - 18 - 44 - 24 - 20 - 88 - 8) / 3)
            let folderHeight = min(146.203, widthHeight, compact ? fittedHeight : 146.203)
        ScrollView {
            VStack(spacing: compact ? 24 : 38) {
                HStack {
                    Text("My inspiration boards").font(MosaicFont.page)
                    Spacer()
                    Button { searching.toggle(); if !searching { query = "" } } label: { Image("Record2BoardsSearch").frame(width: 44,height: 44) }.accessibilityLabel(searching ? "Close board search" : "Search boards")
                    if let openProfile { Button(action: openProfile) { Image("Record2BoardsProfile").frame(width: 38,height: 38).background(MosaicTheme.material,in: Circle()).frame(width:44,height:44) }.accessibilityLabel("Profile") }
                }
                if searching { TextField("Search boards", text: $query).padding(14).background(MosaicTheme.material,in: Capsule()).accessibilityIdentifier("boardSearch") }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: columns), alignment: .center, spacing: 10) {
                    ForEach(store.archive.visibleBoards.filter { query.isEmpty || ($0.title + $0.detail).localizedCaseInsensitiveContains(query) }) { board in
                        NavigationLink { BoardCanvasView(boardID: board.id, capture: capture) } label: {
                            VStack(spacing: 4) {
                                HiFiBoardFolder(board: board).frame(height: folderHeight)
                                Text(board.title).font(MosaicFont.label).multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal:false,vertical:true)
                            }
                        }.buttonStyle(.plain)
                    }
                    Button { creating = true } label: {
                        VStack(spacing: compact ? 12 : 22) { Image("Record2BoardsPlus"); Text("New board").font(MosaicFont.label) }
                            .frame(maxWidth: .infinity).frame(height: folderHeight)
                            .background(RoundedRectangle(cornerRadius: 24).strokeBorder(Color(white: 0.6),style: StrokeStyle(lineWidth: 1,dash: [5,4])))
                    }.buttonStyle(.plain).accessibilityIdentifier("createBoard")
                }
            }.padding(.horizontal,20).padding(.top,18).padding(.bottom,8).frame(maxWidth:contentWidth).frame(maxWidth:.infinity)
        }.contentMargins(.bottom,94,for:.scrollContent).scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively).toolbar(.hidden,for:.navigationBar).background(MosaicTheme.canvas)
        }
            .sheet(isPresented:$creating) { BoardForm(board:MosaicBoard(title:"")) { board, notes in store.update { archive in for note in notes { try archive.save(note) }; archive.saveBoard(board) } } }
    }
}
private struct HiFiBoardFolder: View {
    @EnvironmentObject private var store: MosaicStore
    let board: MosaicBoard
    private var sampleStyle: Int? {
        ["Figure pose reference", "Visual style exploration", "Future project ideas", "Everyday inspiration", "Audiovisual Performance"].firstIndex(of: board.title)
    }
    private var style: Int {
        sampleStyle
            ?? board.id.uuidString.utf8.reduce(0) { ($0 + Int($1)) % 5 }
    }
    private var media: [URL] {
        board.cards.compactMap { card in
            store.archive.notes.first(where: { $0.id == card.noteID })?.attachments.first(where: { [.photo,.screenshot,.drawing].contains($0.kind) })
        }.compactMap { store.repository.mediaURL(for:$0) }
    }
    private var color: Color { [MosaicTheme.purple, MosaicTheme.blue, MosaicTheme.yellow, MosaicTheme.mint, MosaicTheme.coral][style] }
    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 175, geometry.size.height / 146.203)
            let first = [0,3,5,7,9][style]
            ZStack(alignment: .topLeading) {
                if media.isEmpty && sampleStyle != nil {
                    Image("HiFiBoardFolder\(first)").resizable().frame(width: 93.992, height: 54.295).offset(x: 19.79, y: 1.87)
                    Image("HiFiBoardFolder\(first+1)").resizable().frame(width: 107.24, height: 60.061).offset(x: 49.88, y: 20.48)
                } else {
                    folderPhoto(at:0).frame(width:90,height:58).clipShape(RoundedRectangle(cornerRadius:12)).rotationEffect(.degrees(-9)).offset(x:22,y:3)
                    folderPhoto(at:1).frame(width:104,height:60).clipShape(RoundedRectangle(cornerRadius:12)).rotationEffect(.degrees(7)).offset(x:52,y:20)
                }
                // Figma's PNG export retains the frosted fill that Asset Catalog
                // drops from this filtered SVG, including its clipped shadow.
                Image("Record2BoardFront").resizable().frame(width:175,height:344.0/3).offset(y:31.55)
                Image("HiFiBoardArrow").frame(width: 32, height: 32).background(color, in: Circle()).offset(x: 134, y: 106)
            }.frame(width:175,height:146.203,alignment:.topLeading).clipped().scaleEffect(scale,anchor:.topLeading)
                .offset(x:(geometry.size.width-175*scale)/2)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
    @ViewBuilder private func folderPhoto(at index:Int)->some View {
        if !media.isEmpty { AttachmentImage(url:media[index % media.count],label:"Board record") }
        else { RoundedRectangle(cornerRadius:12).fill(MosaicTheme.subtle) }
    }
}
struct BoardForm: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @State var board: MosaicBoard
    let save: (MosaicBoard, [MosaicNote]) -> Bool
    @State private var pendingNotes: [MosaicNote] = []
    @State private var panel: MaterialPanel?
    @State private var importing = false
    @State private var addingLink = false
    @State private var linkText = ""
    @State private var invalidLink = false
    @State private var discarding = false
    @State private var original: MosaicBoard?
    private enum MaterialPanel: String, Identifiable { case records, text, voice; var id:String {rawValue} }
    private var changed: Bool { (original.map { $0 != board } ?? false) || !pendingNotes.isEmpty }
    var body: some View {
        NavigationStack {
            GeometryReader { viewport in
            let topInset:CGFloat = viewport.size.height < 650 ? 24 : 54
            // The Figma composition bleeds beyond the viewport. Reserve only
            // the available area; keep the material controls at their full size.
            let decorationHeight = max(240, min(560, viewport.size.height - topInset - 130))
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    TextField("Add a title…",text:$board.title,axis:.vertical).font(MosaicFont.text(38,"Bold",relativeTo:.largeTitle)).lineLimit(1...3).accessibilityIdentifier("boardTitle").accessibilityLabel("Board name")
                    TextField("Add a description…",text:$board.detail,axis:.vertical).font(MosaicFont.body).lineLimit(1...6).accessibilityLabel("Description")
                    if !board.cards.isEmpty { Text("\(board.cards.count) \(board.cards.count == 1 ? "item" : "items") selected").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted).accessibilityIdentifier("pendingBoardItems") }
                    GeometryReader { geometry in
                        let artworkScale = min(1, decorationHeight / 560, (geometry.size.width + 80) / 402)
                        HiFiNewBoardArtwork().scaleEffect(artworkScale,anchor:.topLeading)
                            .offset(x:-40 - 60.8 * artworkScale,y:-16 * artworkScale)
                        VStack(alignment:.trailing,spacing:12) {
                            material("Add post",icon:"Record2BoardAddPost") { panel = .records }
                            material("Upload file",icon:"HiFiBoardUploadFile") { importing = true }
                            material("Add link",icon:"HiFiBoardAddLink") { addingLink = true }
                            material("Add voice",icon:"Record2BoardVoice") { panel = .voice }
                        }.frame(maxWidth:.infinity,alignment:.trailing).padding(.top,26)
                    }.frame(height:decorationHeight)
                }.padding(.horizontal,40).padding(.top,topInset).frame(maxWidth:440).frame(maxWidth:.infinity)
            }.scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively).background(MosaicTheme.canvas)
                .accessibilityIdentifier("boardFormScroll")
                .navigationTitle("Name your board").navigationBarTitleDisplayMode(.inline).toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if changed { discarding = true } else { dismiss() } } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { board.title = board.title.trimmingCharacters(in: .whitespacesAndNewlines); if save(board,pendingNotes) { dismiss() } }.disabled(board.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("saveBoard") }
                }
                .interactiveDismissDisabled(changed)
                .onAppear { if original == nil { original = board } }
                .alert("Discard board changes?",isPresented:$discarding) { Button("Discard",role:.destructive) { discardMaterials(); dismiss() };Button("Keep editing",role:.cancel) {} }
                .alert("Add link",isPresented:$addingLink) {
                    TextField("https://",text:$linkText).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button("Cancel",role:.cancel) {}
                    Button("Add") {
                        let value=linkText.trimmingCharacters(in:.whitespacesAndNewlines)
                        guard let url=URL(string:value),["http","https"].contains(url.scheme?.lowercased() ?? ""),url.host != nil else { invalidLink=true;return }
                        var note=MosaicNote(text:value);note.titleText=url.host;_ = stage(note);linkText=""
                    }
                }
                .alert("Enter a valid http or https link.",isPresented:$invalidLink) {Button("OK") {addingLink=true}}
                .sheet(item:$panel) { value in
                    switch value {
                    case .records: BoardAddPostSheet(board:board,newPost:{panel = .text}) { ids in ids.forEach {board.add($0)};return true }
                    case .text: BoardTextNoteSheet(save:stage)
                    case .voice: BoardVoiceNoteSheet(save:stage)
                    }
                }
                .fileImporter(isPresented:$importing,allowedContentTypes:[.pdf,.plainText,.image]) { result in
                    do {
                        let url=try result.get();let scoped=url.startAccessingSecurityScopedResource();defer {if scoped {url.stopAccessingSecurityScopedResource()}}
                        let data=try Data(contentsOf:url)
                        let attachment:MosaicAttachment
                        if let image=UIImage(data:data),let jpeg=image.jpegData(compressionQuality:0.9) {attachment=try store.repository.importMedia(jpeg,kind:.photo,extension:"jpg")}
                        else {var file=try store.repository.importMedia(data,kind:.file,extension:url.pathExtension);file.displayName=url.lastPathComponent;attachment=file}
                        var note=MosaicNote(attachments:[attachment]);note.titleText=url.deletingPathExtension().lastPathComponent;_ = stage(note)
                    } catch {store.message=error.localizedDescription}
                }
            }
        }
        .presentationDetents([.large]).presentationDragIndicator(.hidden).presentationBackground(MosaicTheme.canvas)
    }
    private func material(_ title:String,icon:String,action:@escaping()->Void) -> some View {Button(action:action) {HStack(spacing:8) {Image(icon);Text(title).font(MosaicFont.label)}.frame(width:136,height:44).background(MosaicTheme.subtle,in:Capsule())}.buttonStyle(.plain)}
    private func stage(_ note:MosaicNote) -> Bool {pendingNotes.append(note);board.add(note.id);return true}
    private func discardMaterials() {for note in pendingNotes {for attachment in note.attachments {if let url=store.repository.mediaURL(for:attachment) {try? FileManager.default.removeItem(at:url)}}}}
}
private struct HiFiNewBoardArtwork: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            Image("HiFiBoardNewBacking").resizable().frame(width: 318, height: 386)
            Image("HiFiBoardNewPaper").resizable().frame(width: 318, height: 386)
            Image("HiFiBoardNewFold").resizable().frame(width: 318, height: 386)
            RoundedRectangle(cornerRadius: 5.5)
                .fill(Color(red: 171 / 255, green: 195 / 255, blue: 220 / 255).opacity(0.33))
                .frame(width: 160, height: 11).rotationEffect(.degrees(-5.8))
                .position(x: 162.1465, y: 77.3865)
            RoundedRectangle(cornerRadius: 5.5)
                .fill(Color(red: 171 / 255, green: 195 / 255, blue: 220 / 255).opacity(0.33))
                .frame(width: 106, height: 11).rotationEffect(.degrees(-5.8))
                .position(x: 137.2845, y: 106.118)
            Image("HiFiBoardNewLowerPaper").resizable().frame(width: 182, height: 251)
                .offset(x: 351, y: 371)
            // The SVG includes the original shadow beyond the 218 × 158 photo frame.
            Image("Record2BoardNewPhoto").resizable().frame(width: 256, height: 196)
                .offset(x: -18, y: -9)
                .frame(width: 218, height: 158, alignment: .topLeading)
                .rotationEffect(.degrees(9.5)).offset(x: 106.464, y: 352.907)
        }.frame(width: 530, height: 620, alignment: .topLeading)
            .accessibilityHidden(true).allowsHitTesting(false)
    }
}
struct AddToBoardSheet: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    let note: MosaicNote
    var completion: ((String) -> Void)? = nil
    @State private var query = ""
    @State private var selectedID: UUID?
    @State private var addedTitle: String?
    @State private var creating = false
    private var boards: [MosaicBoard] {
        store.archive.visibleBoards.filter { query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(addedTitle == nil ? "Add to board" : "Added to board").font(MosaicFont.panel); Spacer()
                    Button { dismiss() } label: { Text("×").font(.title2).frame(width: 44, height: 44).background(MosaicTheme.canvas, in: RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(MosaicTheme.line)) }.accessibilityLabel("Close add to board")
                }
                if let addedTitle {
                    Text("Added to \(addedTitle).").font(MosaicFont.label).foregroundStyle(MosaicTheme.muted)
                    Button("Done") { dismiss() }.buttonStyle(MosaicButtonStyle(primary: true)).padding(.top, 18)
                } else {
                    HStack(spacing: 10) {
                        Image("FinalFindSearch")
                        TextField("Search boards", text: $query).font(MosaicFont.label).accessibilityIdentifier("addToBoardSearch")
                    }.padding(.horizontal, 16).frame(minHeight: 44).background(MosaicTheme.subtle, in: Capsule())
                    Text("Your boards").font(MosaicFont.page)
                    TagFlow(spacing: 6) {
                        ForEach(boards) { board in
                            Button { selectedID = selectedID == board.id ? nil : board.id } label: {
                                HStack(spacing: 8) {
                                    if selectedID == board.id { Image(systemName: "checkmark").font(.caption) }
                                    Text(board.title).font(MosaicFont.label).lineLimit(2)
                                }.padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(selectedID == board.id ? MosaicTheme.material : MosaicTheme.canvas, in: Capsule())
                                    .overlay(Capsule().strokeBorder(selectedID == board.id ? MosaicTheme.ink : MosaicTheme.line, lineWidth: 1))
                            }.buttonStyle(.plain).accessibilityIdentifier("select-board-\(board.id)")
                                .accessibilityAddTraits(selectedID == board.id ? .isSelected : [])
                        }
                    }
                    if boards.isEmpty {
                        Text(query.isEmpty ? "Create a board to collect related records." : "No matching boards.").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)
                        Button("Create a board") { creating = true }.font(MosaicFont.label)
                    }
                }
            }.padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 16)
        }.scrollDismissesKeyboard(.interactively).foregroundStyle(MosaicTheme.ink)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if addedTitle == nil {
                    Button("Add to board") { addRecord() }.font(MosaicFont.label).frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(.white).background(selectedID == nil ? Color(white: 0.67) : MosaicTheme.action, in: RoundedRectangle(cornerRadius: 16))
                        .disabled(selectedID == nil).accessibilityIdentifier("confirmAddToBoard")
                        .padding(.horizontal, 20).padding(.vertical, 12).background(MosaicTheme.canvas)
                }
            }
            .presentationDetents([.height(350), .large]).presentationDragIndicator(.visible).presentationCornerRadius(24).presentationBackground(MosaicTheme.canvas)
            .sheet(isPresented: $creating) {
                BoardForm(board: MosaicBoard(title: query)) { board, notes in
                    if store.update({ archive in for note in notes { try archive.save(note) }; archive.saveBoard(board) }) { selectedID = board.id; query = ""; return true }
                    return false
                }
            }
    }
    private func addRecord() {
        guard let selectedID, var board = store.archive.visibleBoards.first(where: { $0.id == selectedID }) else { return }
        board.add(note.id)
        guard store.update({ $0.saveBoard(board) }) else { return }
        if let completion { completion(board.title); dismiss() } else { addedTitle = board.title }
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
    enum Panel: String, Identifiable { case edit, records, links, demo, quick, text, draw, voice, spark; var id: String { rawValue } }
    private var board: MosaicBoard? { store.archive.boards?.first { $0.id == boardID } }
    private func note(_ id: UUID) -> MosaicNote? { store.archive.notes.first { $0.id == id } }
    var body: some View {
        Group {
            if let board {
                GeometryReader { geometry in
                    let contentWidth = min(geometry.size.width, geometry.size.width >= 600 ? 900 : 402)
                    let canvasViewportWidth = max(0, contentWidth - 40)
                ScrollView {
                    VStack(spacing:16) {
                        HStack {
                            Button { dismiss() } label:{Image("HiFiBoardBack").frame(width:28,height:44)}.accessibilityLabel("Back")
                            Text(board.title).font(MosaicFont.body).lineLimit(1);Spacer()
                            Menu { Button("Edit board") {panel = .edit};Button("Manage links") {panel = .links};Button("AI links · Local demo") {panel = .demo};Button("Delete board",role:.destructive) {deleting=true} } label:{Image("HiFiBoardMore").frame(width:44,height:44)}.accessibilityLabel("Board options")
                        }
                        VStack(alignment:.leading,spacing:8) {
                            Text(board.title).font(MosaicFont.panel)
                            if !board.detail.isEmpty {Text(board.detail).font(MosaicFont.body)}
                            HStack(spacing:8) {
                                Image("HiFiBoardImage").accessibilityHidden(true)
                                Text("\(board.cards.filter { note($0.noteID) != nil }.count) items")
                                Text("|").accessibilityHidden(true)
                                Image("HiFiBoardCalendar").accessibilityHidden(true)
                                Text("Created \(board.createdAt.formatted(.dateTime.month(.abbreviated).day().year().locale(Locale(identifier:"en_US"))))")
                            }.font(MosaicFont.meta).lineLimit(1).minimumScaleFactor(0.75)
                        }.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:20))
                            .overlay(RoundedRectangle(cornerRadius:20).strokeBorder(MosaicTheme.line))
                        ScrollView(.horizontal) {
                        ZStack(alignment:.topLeading) {
                            ForEach(board.connections) { link in
                                if note(link.from) != nil,note(link.to) != nil,let a=board.cards.first(where:{$0.noteID == link.from}),let b=board.cards.first(where:{$0.noteID == link.to}) {
                                    Path { p in p.move(to:CGPoint(x:max(a.x,0)+64,y:max(a.y,0)+47));p.addQuadCurve(to:CGPoint(x:max(b.x,0)+64,y:max(b.y,0)+47),control:CGPoint(x:181,y:210)) }.stroke(.gray,style:StrokeStyle(lineWidth:1,dash:[4,5]))
                                }
                            }
                            ForEach(board.cards) { card in
                                if let value=note(card.noteID) {
                                    BoardDraggableCard(card:card,note:value,open:{openedRecord=value.id},move:{x,y in change {b in if let i=b.cards.firstIndex(where:{$0.id == card.id}) {b.cards[i].x=x;b.cards[i].y=y} }})
                                        .contextMenu { Button("Remove from board",role:.destructive) {change {$0.cards.removeAll {$0.id == card.id};$0.connections.removeAll {$0.from == card.noteID || $0.to == card.noteID}}} }
                                }
                            }
                            canvasAction("Add post",icon:"HiFiBoardAddPost",x:0,y:182) {panel = .records}
                            canvasAction("Upload file",icon:"HiFiBoardUploadFile",x:200,y:208) {importingFile=true}
                            canvasAction("AI Idea Spark",icon:"HiFiBoardSpark",x:141,y:311) {panel = .spark}
                        }.frame(width:max(max(362,canvasViewportWidth),CGFloat(board.cards.map { $0.x + 140 }.max() ?? 0)),height:max(430,(board.cards.map { $0.y + 114 }.max() ?? 0))).accessibilityIdentifier("boardCanvas")
                        }.frame(width:canvasViewportWidth).accessibilityIdentifier("boardCanvasScroll")
                        HStack {
                            Button { panel = .quick } label: { HStack(spacing:8) { Image("HiFiBoardCompose"); Text("Quick note").font(MosaicFont.label) }.padding(.horizontal,20).frame(height:44).foregroundStyle(.white).background(MosaicTheme.action,in:Capsule()) }
                                .buttonStyle(.plain).accessibilityIdentifier("boardQuickNote")
                            Spacer()
                        }.padding(.top,12).padding(.bottom,24)
                    }.padding(.horizontal,20).padding(.top,8).frame(maxWidth:contentWidth).frame(maxWidth:.infinity)
                }.accessibilityIdentifier("boardScroll").toolbar(.hidden,for:.navigationBar).preference(key:WireframeChromeHiddenKey.self,value:true)
                }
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
                    case .edit: BoardForm(board: board) { value, notes in store.update { archive in for note in notes { try archive.save(note) }; archive.saveBoard(value) } }
                    case .records: BoardAddPostSheet(board: board, newPost: { self.panel = .text }) { ids in
                        guard var next = self.board else { return false }; ids.forEach { next.add($0) }
                        return store.update { $0.saveBoard(next) }
                    }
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
                    case .quick: BoardQuickNoteSheet { kind in self.panel = kind }
                    case .text: BoardTextNoteSheet(save: saveToBoard)
                    case .draw: SketchSheet { image in
                        do {
                            guard let data = image.pngData() else { return }
                            let attachment = try store.repository.importMedia(data,kind:.drawing,extension:"png")
                            var note = MosaicNote(attachments:[attachment]); note.titleText = "Quick sketch"
                            _ = saveToBoard(note)
                        } catch { store.message = error.localizedDescription }
                    }
                    case .voice: BoardVoiceNoteSheet(save: saveToBoard)
                    case .spark: BoardSparkSheet(save: saveToBoard)
                    }
                }
            }
    }
    private func canvasAction(_ title:String,icon:String,x:CGFloat,y:CGFloat,action:@escaping()->Void) -> some View {Button(action:action) {HStack(spacing:8) {Image(icon);Text(title).font(MosaicFont.label)}.padding(.horizontal,16).frame(height:44).background(MosaicTheme.canvas,in:Capsule()).overlay(Capsule().strokeBorder(MosaicTheme.line)).shadow(color:.black.opacity(0.07),radius:3,y:2)}.buttonStyle(.plain).offset(x:x,y:y)}
    private func saveToBoard(_ note: MosaicNote) -> Bool {
        guard store.archive.boards?.contains(where: { $0.id == boardID }) == true else { return false }
        return store.update { archive in
            guard var next = archive.boards?.first(where: { $0.id == boardID }) else { return }
            try archive.save(note); next.add(note.id); archive.saveBoard(next)
        }
    }
    private func change(_ edit: (inout MosaicBoard) -> Void) { guard var next = board else { return }; edit(&next); store.update { $0.saveBoard(next) } }
    private func panelShell<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View { NavigationStack { content().navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { panel = nil } } } } }
}
private struct BoardAddPostSheet: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    let board: MosaicBoard
    let newPost: () -> Void
    let save: ([UUID]) -> Bool
    @State private var query = ""
    @State private var selected: Set<UUID> = []
    private var notes: [MosaicNote] { store.archive.notes.filter { query.isEmpty || ($0.title + " " + $0.text).localizedCaseInsensitiveContains(query) } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                BoardSheetHeader(title: "Add post", close: { dismiss() })
                Text("Choose an existing post or create a new one.").font(MosaicFont.label).foregroundStyle(MosaicTheme.muted)
                Button(action: newPost) { HStack { Image("BoardsIconPlus").resizable().scaledToFit().frame(width:18,height:18); Text("New post").font(MosaicFont.page); Spacer(); Text("›") }.padding(.horizontal,16).frame(minHeight:44).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:16)).overlay(RoundedRectangle(cornerRadius:16).strokeBorder(MosaicTheme.line)) }.buttonStyle(.plain)
                HStack { Image("HiFiFindSearch"); TextField("Search records",text:$query).font(MosaicFont.label).accessibilityIdentifier("boardRecordSearch") }.padding(.horizontal,16).frame(minHeight:44).background(MosaicTheme.subtle,in:Capsule())
                ForEach(notes) { note in
                    let present = board.cards.contains { $0.noteID == note.id }
                    Button {
                        if !present { if selected.contains(note.id) { selected.remove(note.id) } else { selected.insert(note.id) } }
                    } label: {
                        HStack(spacing:12) {
                            HiFiRecordPreview(note:note).frame(width:54,height:44).clipShape(RoundedRectangle(cornerRadius:12))
                            Text(note.title).font(MosaicFont.page).lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)
                            if selected.contains(note.id) || present { Image(systemName:"checkmark") } else { Image(systemName:"square").foregroundStyle(MosaicTheme.muted) }
                        }.padding(8).padding(.trailing,8).frame(minHeight:58)
                            .background(selected.contains(note.id) ? MosaicTheme.material : MosaicTheme.canvas,in:RoundedRectangle(cornerRadius:16))
                            .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(selected.contains(note.id) ? MosaicTheme.ink : MosaicTheme.line,lineWidth:selected.contains(note.id) ? 1.5 : 1))
                    }.buttonStyle(.plain).disabled(present).accessibilityIdentifier("board-add-post-\(note.id)").accessibilityValue(present ? "Already on board" : selected.contains(note.id) ? "Selected" : "Not selected")
                }
                if notes.isEmpty { Text("No matching records.").font(MosaicFont.label).foregroundStyle(MosaicTheme.muted).padding(.vertical,20) }
            }.padding(.horizontal,20).padding(.top,12).padding(.bottom,12)
        }.scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge:.bottom) {
                Button("Add selected post") { if save(store.archive.notes.filter { selected.contains($0.id) }.map(\.id)) { dismiss() } }
                    .font(MosaicFont.label).frame(maxWidth:.infinity,minHeight:48).foregroundStyle(.white)
                    .background(selected.isEmpty ? MosaicTheme.secondary : MosaicTheme.action,in:RoundedRectangle(cornerRadius:16))
                    .disabled(selected.isEmpty).accessibilityIdentifier("confirmBoardPosts")
                    .padding(.horizontal,20).padding(.vertical,12).background(MosaicTheme.canvas)
            }
            .presentationDetents([.height(480),.large]).presentationDragIndicator(.visible).presentationCornerRadius(24).presentationBackground(MosaicTheme.canvas)
    }
}

private struct BoardSheetHeader: View {
    let title: String
    let close: () -> Void
    var body: some View {
        HStack { Text(title).font(MosaicFont.panel); Spacer(); Button(action:close) { Image("FinalFindClose").frame(width:44,height:44) }.accessibilityLabel("Close \(title.lowercased())") }
    }
}

private struct BoardQuickNoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let choose: (BoardCanvasView.Panel) -> Void
    var body: some View {
        ViewThatFits(in: .vertical) {
            sheetContent
            ScrollView { sheetContent }.scrollBounceBehavior(.basedOnSize)
        }
        .presentationDetents([.height(150), .large]).presentationDragIndicator(.visible).presentationCornerRadius(24).presentationBackground(MosaicTheme.canvas)
    }
    private var sheetContent: some View {
        VStack(alignment:.leading,spacing:12) {
            BoardSheetHeader(title:"Quick note",close:{dismiss()})
            ViewThatFits(in: .horizontal) {
            HStack(spacing:10) {
                quick("Text",icon:nil,kind:.text)
                quick("Draw",icon:"HiFiBoardPencil",kind:.draw)
                quick("Voice",icon:"HiFiBoardVoice",kind:.voice)
            }
            VStack(spacing:10) {
                quick("Text",icon:nil,kind:.text)
                quick("Draw",icon:"HiFiBoardPencil",kind:.draw)
                quick("Voice",icon:"HiFiBoardVoice",kind:.voice)
            }
            }
        }.padding(.horizontal,20).padding(.top,12).padding(.bottom,20)
    }
    private func quick(_ title:String,icon:String?,kind:BoardCanvasView.Panel) -> some View {
        Button { choose(kind) } label:{ HStack(spacing:8) {if let icon {Image(icon)} else {Text("T").font(MosaicFont.page)};Text(title).font(MosaicFont.label)}.frame(maxWidth:.infinity,minHeight:44).background(MosaicTheme.subtle,in:Capsule()).overlay(Capsule().strokeBorder(MosaicTheme.line)) }.buttonStyle(.plain).accessibilityLabel(title)
    }
}

private struct BoardTextNoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let save: (MosaicNote) -> Bool
    @State private var text = ""
    @State private var discard = false
    @FocusState private var focused: Bool
    var body: some View {
        NavigationStack {
            TextEditor(text:$text).font(MosaicFont.body).padding(16).focused($focused).accessibilityIdentifier("boardQuickText")
                .navigationTitle("Quick note").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) {Button("Cancel") {if text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {dismiss()} else {discard=true}}}
                    ToolbarItem(placement:.confirmationAction) {Button("Save to board") {if save(MosaicNote(text:text)) {dismiss()}}.disabled(text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)}
                }
                .alert("Discard this note?",isPresented:$discard) {Button("Discard",role:.destructive) {dismiss()};Button("Keep editing",role:.cancel) {}}
                .interactiveDismissDisabled(!text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                .onAppear {focused=true}
        }
    }
}

private struct BoardVoiceNoteSheet: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var audio = AudioService()
    @State private var starting = false
    @State private var permissionTask: Task<Void, Never>?
    @State private var errorText: String?
    let save: (MosaicNote) -> Bool
    var body: some View {
        ViewThatFits(in: .vertical) {
            sheetContent
            ScrollView { sheetContent }.scrollBounceBehavior(.basedOnSize)
        }
        .presentationDetents([.height(320), .large]).presentationDragIndicator(.visible).presentationBackground(MosaicTheme.canvas)
        .onDisappear {permissionTask?.cancel();if let recording=audio.stop() {try? FileManager.default.removeItem(at:recording.url)}}
    }
    private var sheetContent: some View {
        VStack(spacing:24) {
            BoardSheetHeader(title:"Voice note",close:{dismiss()})
            Text(recordingTime(audio.elapsed)).font(MosaicFont.text(40,"Bold",relativeTo:.largeTitle)).monospacedDigit()
            Text(audio.isRecording ? "Recording…" : "Record a thought for this board.").font(MosaicFont.label)
            if let errorText {Text(errorText).font(MosaicFont.meta).foregroundStyle(.red)}
            Button(audio.isRecording ? "Stop and save" : "Start recording") {
                if audio.isRecording { finishRecording() }
                else { starting=true; permissionTask = Task { do {try await audio.start()} catch is CancellationError {} catch {errorText=error.localizedDescription};starting=false } }
            }.buttonStyle(MosaicButtonStyle(primary:true)).disabled(starting).accessibilityIdentifier("boardVoiceRecord")
        }.padding(20)
    }
    private func finishRecording() {
        guard let recording=audio.stop() else {return}
        defer {try? FileManager.default.removeItem(at:recording.url)}
        do {
            let attachment=try store.repository.importMedia(Data(contentsOf:recording.url),kind:.audio,extension:"m4a",duration:recording.duration)
            var note=MosaicNote(attachments:[attachment]);note.titleText="Voice note"
            if save(note) {dismiss()}
        } catch {errorText=error.localizedDescription}
    }
}

private struct BoardSparkSheet: View {
    @Environment(\.dismiss) private var dismiss
    let save: (MosaicNote) -> Bool
    @State private var index=0
    private let ideas:[(String,String)] = [
        ("Contrast in everyday objects","Try combining familiar objects with unexpected textures and shapes."),
        ("Change the viewpoint","Imagine this idea through someone else’s eyes. What would they notice first? Save three details for your next exploration."),
        ("Make one small experiment","Choose one color, shape or phrase on this board. Make a quick variation and compare it with your starting point.")
    ]
    var body: some View {
        ScrollView {
            VStack(spacing:24) {
                HStack(alignment:.top) {
                    Button {dismiss()} label:{Image("Wf2001456IconBack").frame(width:44,height:44).background(MosaicTheme.subtle,in:Circle())}.accessibilityLabel("Back to board")
                    Spacer()
                    VStack(spacing:2) {Text("Spark Ideas").font(MosaicFont.panel);Text("\(index+1) / \(ideas.count)").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)}
                    Spacer(); Color.clear.frame(width:44,height:44)
                }
                ZStack(alignment:.topLeading) {
                    Image("HiFiBoardSparkBacking").offset(x:0,y:0)
                    Image("HiFiBoardSparkPaper").offset(x:14,y:7)
                    Image("HiFiBoardSparkFold").offset(x:230,y:218)
                    VStack(alignment:.leading,spacing:6) {Text(ideas[index].0).font(MosaicFont.panel);Text(ideas[index].1).font(MosaicFont.body)}.frame(width:225,alignment:.leading).padding(.top,26).padding(.leading,34)
                }.frame(width:281,height:285).padding(.vertical,70)
                HStack(alignment:.top,spacing:36) {
                    Button {index=(index+1)%ideas.count} label:{VStack(spacing:10) {Image("HiFiBoardSparkSkip").frame(width:60,height:60).background(MosaicTheme.subtle,in:Circle());Text("Skip").font(MosaicFont.meta)}}.accessibilityIdentifier("sparkSkip")
                    Button {
                        var note=MosaicNote(text:ideas[index].1,tags:["Idea Spark"]);note.titleText=ideas[index].0
                        if save(note) {dismiss()}
                    } label:{VStack(spacing:10) {Image("HiFiBoardSparkAdd").frame(width:60,height:60).background(MosaicTheme.subtle,in:Circle());Text("Add to board").font(MosaicFont.meta)}}.accessibilityIdentifier("sparkAdd")
                }.buttonStyle(.plain)
                Text("Local demo · No AI service connected").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted).multilineTextAlignment(.center).padding(.top,8)
            }.padding(20)
        }.presentationDetents([.large]).presentationDragIndicator(.hidden).presentationBackground(MosaicTheme.canvas)
    }
}

private struct BoardDraggableCard: View {
    let card: MosaicBoardCard
    let note: MosaicNote
    let open: () -> Void
    let move: (Double, Double) -> Void
    @GestureState private var offset = CGSize.zero
    var body: some View {
        // The decorative preview is hidden from accessibility. The independently
        // exposed card owns its title, activation action, and drag semantics.
        ZStack {
            HiFiRecordPreview(note: note, showsText: true).clipShape(RoundedRectangle(cornerRadius:16))
            RoundedRectangle(cornerRadius:16).strokeBorder(MosaicTheme.line)
        }.frame(width:128,height:94)
            .contentShape(RoundedRectangle(cornerRadius:16))
            .onTapGesture(perform:open)
            .offset(x:max(card.x,0)+offset.width,y:max(card.y,0)+offset.height)
            .gesture(DragGesture(minimumDistance:8).updating($offset) {v,state,_ in state=v.translation}.onEnded {v in move(max(0,card.x+v.translation.width),max(0,card.y+v.translation.height))})
            .accessibilityElement(children:.ignore).accessibilityLabel(note.title).accessibilityAddTraits(.isButton).accessibilityAction { open() }
            .accessibilityIdentifier("board-card-\(note.id)")

    }
}
