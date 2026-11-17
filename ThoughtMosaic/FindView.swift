import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var filter = MosaicNoteFilter()
    @AppStorage("findUsesList") private var listLayout = false
    @State private var tagOverview = true
    @State private var showTagMenu = false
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
            VStack(alignment: .leading, spacing: 14) {
                searchBar
                tagBar.zIndex(2)
                if !store.archive.allDrafts.isEmpty {
                    NavigationLink { DraftsView(capture:capture) } label: { Label("Drafts · \(store.archive.allDrafts.count)", systemImage: "doc.text").font(.subheadline).lineLimit(1) }
                        .accessibilityIdentifier("resumeDraft")
                }
                if filter.favoritesOnly { Label("Favorites only", systemImage: "star.fill").font(.caption) }
                if showingTags {
                    HStack(alignment:.top,spacing:12) {
                        ForEach(0..<2) { column in
                            VStack(spacing:8) {
                                ForEach(Array(tags.enumerated()).filter { $0.offset % 2 == column }.map(\.element), id: \.self) { tag in
                                    Button { filter.tag = tag; tagOverview = false } label: {
                                        VStack(alignment:.leading,spacing:8) {
                                            Group {
                                                if tag == "Colors" { VStack(spacing:8) { RoundedRectangle(cornerRadius:16).fill(MosaicTheme.placeholder);RoundedRectangle(cornerRadius:16).fill(MosaicTheme.placeholder).frame(height:40) } }
                                                else { HStack(alignment:.bottom,spacing:4) { RoundedRectangle(cornerRadius:16).fill(MosaicTheme.placeholder);RoundedRectangle(cornerRadius:16).fill(Color(white:243/255)).frame(height:tag == "Shows" ? 66 : 88) } }
                                            }.frame(height:tag == "Shows" ? 94 : 126).padding(.bottom,8)
                                            Text(tag).font(MosaicFont.label)
                                            Text("\(store.archive.records(tag: tag).count) records").font(MosaicFont.meta)
                                        }.padding(12).padding(.top,4).frame(maxWidth:.infinity,alignment:.leading)
                                            .background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:24))
                                    }.buttonStyle(.plain).accessibilityIdentifier("tag-group-\(tag)")
                                }
                            }.frame(maxWidth:.infinity)
                        }
                    }.padding(.top,30)
                } else if notes.isEmpty {
                    ContentUnavailableView("No records found", systemImage: "magnifyingglass", description: Text("Try a different search or add a new record."))
                } else if listLayout {
                    LazyVStack(spacing: 8) { ForEach(notes) { note in noteLink(note, row: true) } }.padding(.top,48)
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(0..<2) { column in
                            LazyVStack(spacing: 8) {
                                ForEach(Array(notes.enumerated()).filter { $0.offset % 2 == column }.map(\.element)) { note in noteLink(note, row: false) }
                            }.frame(maxWidth: .infinity)
                        }
                    }.padding(.top,30)
                }
            }.padding(20).frame(maxWidth: 440).frame(maxWidth: .infinity)
        }.scrollDismissesKeyboard(.interactively).background(MosaicTheme.canvas)
            .navigationTitle("Find").navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden,for:.navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { capture(MosaicNote(), .direct) } label: { Image(systemName: "plus") }
                        .accessibilityLabel("New record").accessibilityIdentifier("newNote")
                }
            }
            .alert("Move to recently deleted？", isPresented: Binding(get: { deletingNote != nil }, set: { if !$0 { deletingNote = nil } })) { Button("Delete record", role: .destructive) { if let deletingNote { store.update { $0.trashNote(deletingNote.id) } }; deletingNote = nil }; Button("Cancel", role: .cancel) { deletingNote = nil } } message: { Text("You can restore this record within 30 days.") }
            .sheet(item: $boarding) { AddToBoardSheet(note: $0) }
            .sheet(item: $tagging) { note in TagSheet(selected: note.tags, recent: store.archive.recentTags, available: store.archive.allTags) { store.tags($0, for: note) } }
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
                TextField("Search ideas", text: $filter.query).submitLabel(.search).accessibilityIdentifier("findSearch")
                if !filter.query.isEmpty { Button { filter.query = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Clear search") }
            }.padding(.horizontal, 14).frame(minHeight: 48).background(MosaicTheme.material, in: Capsule())
            Menu {
                Toggle("Favorites only", isOn: $filter.favoritesOnly)
                Picker("Category", selection: $filter.category) {
                    Text("All categories").tag(Optional<MosaicCategory>.none)
                    ForEach(MosaicCategory.allCases) { Text($0.title).tag(Optional($0)) }
                }
                Button("Last 7 days") { filter.since = Calendar.current.date(byAdding: .day, value: -7, to: .now) }
                Button("Clear filters") { filter = MosaicNoteFilter(); tagOverview = false }
            } label: { Image("FindIconFilter").frame(width: 44, height: 44) }
                .accessibilityLabel("Filter records").accessibilityIdentifier("findFilter")
        }
    }
    private var tagBar: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button { showTagMenu.toggle() } label: { TagChip(text: "All", selected: filter.tag == nil) }.accessibilityIdentifier("allTagsMenu").simultaneousGesture(LongPressGesture().onEnded { _ in showTagMenu = true })
                    ForEach(tags, id: \.self) { tag in
                        Button { filter.tag = tag; tagOverview = false; showTagMenu = false } label: { TagChip(text: tag, selected: filter.tag == tag) }
                    }
                }.buttonStyle(.plain)
            }
            Button { listLayout = false; tagOverview = false } label: { Image("FindIconGrid").frame(width: 44, height: 44) }
                .background(!listLayout ? MosaicTheme.subtle : .clear, in: Circle()).accessibilityLabel("Grid view").accessibilityIdentifier("findGrid")
            Button { listLayout = true; tagOverview = false } label: { Image("FindIconList").frame(width: 44, height: 44) }
                .background(listLayout ? MosaicTheme.subtle : .clear, in: Circle()).accessibilityLabel("List view").accessibilityIdentifier("findList")
        }.overlay(alignment:.topLeading) {
            if showTagMenu {
                ScrollView {
                  VStack(spacing:0) {
                    ForEach(["All"] + tags, id: \.self) { tag in
                        Button {
                            filter.tag = tag == "All" ? nil : tag
                            tagOverview = tag == "All"
                            showTagMenu = false
                        } label: {
                            Text(tag).font(MosaicFont.label).frame(width:96,height:51,alignment:.leading).padding(.horizontal,12)
                                .background((filter.tag ?? "All") == tag ? MosaicTheme.subtle : .clear,in:RoundedRectangle(cornerRadius:16)).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                  }
                }.frame(width:136, height:min(CGFloat(tags.count + 1) * 51, 255)).padding(8).background(MosaicTheme.line,in:RoundedRectangle(cornerRadius:24)).shadow(color:.black.opacity(0.12),radius:3,y:3).offset(y:52)
            }
        }
    }
    private func noteLink(_ note: MosaicNote, row: Bool) -> some View {
        NavigationLink { MosaicNoteDetailView(noteID: note.id, capture: capture) } label: { MosaicNoteCard(note: note, row: row, height:[238,186,148,200][(notes.firstIndex(where:{$0.id == note.id}) ?? 0) % 4]) }
            .buttonStyle(.plain).accessibilityIdentifier("note-\(note.id)")
            .contextMenu {
                Button { tagging = note } label: { Label("Edit tags", image: "ActionIconTag") }
                Button { store.favorite(note) } label: { Label(note.isFavorite == true ? "Remove favorite" : "Favorite record", image: "ActionIconStar") }
                Button("Add to board") { boarding = note }
                Button("Delete record", role: .destructive) { deletingNote = note }
                Button("Edit record") { capture(note, .direct) }
            }
    }
}

struct MosaicNoteCard: View {
    @EnvironmentObject private var store: MosaicStore
    let note: MosaicNote
    var row = false
    var height: CGFloat = 238
    var body: some View {
        Group {
            if row {
                HStack(spacing:12) { preview.frame(width:108,height:78).clipped(); Text(note.title).font(MosaicFont.label).lineLimit(2).frame(maxWidth:.infinity,alignment:.leading) }
                    .padding(8).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:24))
            } else {
                ZStack(alignment:.bottomLeading) {
                    preview
                    Text(note.title).font(MosaicFont.label).lineLimit(3).padding(.horizontal,14).padding(.bottom,20).frame(maxWidth:.infinity,alignment:.leading)
                }.frame(height:height).background(MosaicTheme.placeholder).clipShape(RoundedRectangle(cornerRadius:16))
            }
        }.foregroundStyle(MosaicTheme.ink)
    }
    @ViewBuilder private var preview: some View {
        if let image=note.attachments.first(where:{$0.kind == .photo || $0.kind == .screenshot || $0.kind == .drawing}),let url=store.repository.mediaURL(for:image) { AttachmentImage(url:url,label:image.label).clipShape(RoundedRectangle(cornerRadius:16)) }
        else { RoundedRectangle(cornerRadius:16).fill(MosaicTheme.placeholder) }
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
                    VStack(spacing:0) {
                        HStack {
                            Button { dismiss() } label:{Image("Wf2001247IconBack").frame(width:44,height:44)}.accessibilityLabel("Back")
                            Spacer()
                            Button { store.favorite(note) } label:{Image("ActionIconStar").frame(width:44,height:44).background(note.isFavorite == true ? MosaicTheme.line : .clear,in:Circle())}.accessibilityLabel(note.isFavorite == true ? "Remove favorite" : "Favorite record").accessibilityIdentifier("favoriteRecord")
                        }.padding(.horizontal,20).padding(.top,8).padding(.bottom,20)
                        VStack(spacing: 12) {
                            if note.attachments.isEmpty { MosaicTheme.placeholder.frame(height:410) }
                            ForEach(note.attachments) { attachment in
                                if attachment.kind == .audio,let url=store.repository.mediaURL(for:attachment) { Button(audio.playingID == attachment.id ? "Stop playing" : "Play audio") { do { try audio.play(attachment,at:url) } catch { store.message=error.localizedDescription } }.frame(minHeight:44).padding(.bottom,26) }
                                else if attachment.kind == .file,let url=store.repository.mediaURL(for:attachment) { ShareLink(item:url) { Label(attachment.label,systemImage:"doc").frame(minHeight:44) }.padding(.bottom,26) }
                                else if let url=store.repository.mediaURL(for:attachment) { AttachmentImage(url:url,label:attachment.label).frame(height:410) }
                                else { MosaicTheme.placeholder.frame(height:410).accessibilityLabel(attachment.label) }
                            }
                        }.accessibilityIdentifier("recordMaterials")
                        VStack(alignment:.leading,spacing:20) {
                            HStack(alignment:.top) {
                                Text(note.title).font(MosaicFont.title).frame(maxWidth:.infinity,alignment:.leading)
                                Button("Edit") { capture(note,.direct) }.font(MosaicFont.label).padding(.horizontal,16).frame(height:42).background(MosaicTheme.material,in:Capsule()).accessibilityIdentifier("editRecord")
                            }
                            StructuredNoteContent(note:note)
                            TagFlow { ForEach(note.tags,id:\.self) { TagChip(text:$0) } }
                            Button("Add to board") { addingToBoard=true }.font(MosaicFont.label).frame(maxWidth:.infinity,minHeight:64).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:24)).accessibilityIdentifier("addToBoard")
                        }.padding(20).background(.white,in:UnevenRoundedRectangle(topLeadingRadius:24,topTrailingRadius:24)).offset(y:-26)
                    }.frame(maxWidth:440).frame(maxWidth:.infinity)
                }.toolbar(.hidden,for:.navigationBar).preference(key:WireframeChromeHiddenKey.self,value:true)
            } else { ContentUnavailableView("Record removed", systemImage: "doc") }
        }.alert("Move to recently deleted？", isPresented: $deleting) { Button("Delete record", role: .destructive) { if store.update({ $0.trashNote(noteID) }) { dismiss() } }; Button("Cancel", role: .cancel) {} } message: { Text("You can restore this record within 30 days.") }.sheet(isPresented: $addingToBoard) { if let note { AddToBoardSheet(note: note) } }.navigationTitle("Record details").navigationBarTitleDisplayMode(.inline).background(MosaicTheme.canvas).onDisappear { audio.stopPlayback() }
    }
}
