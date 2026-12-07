import SwiftUI

private enum FindBottomChrome {
    // The root navigation capsule occupies 76 pt plus its 18 pt bottom inset.
    // Leave another 16 pt so Undo is visible and tappable above that overlay.
    static let clearance: CGFloat = 110
}

struct LibraryView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var filter = MosaicNoteFilter()
    @AppStorage("findUsesList") private var listLayout = false
    @State private var tagOverview = true
    @State private var showDateRange = false
    @State private var tagging: MosaicNote?
    @State private var deletingNote: MosaicNote?
    @State private var boarding: MosaicNote?
    @State private var deletedID: UUID?
    let capture: (MosaicNote, CaptureEntry) -> Void
    private var notes: [MosaicNote] {
        let matching = store.archive.notes.filter(filter.matches)
        return filter.recentlyViewedOnly ? matching.sorted { ($0.lastViewedAt ?? .distantPast) > ($1.lastViewedAt ?? .distantPast) } : matching
    }
    private var tags: [String] { MosaicNote.normalizedTags(store.archive.notes.flatMap(\.tags)) }
    private var untagged: [MosaicNote] { store.archive.notes.filter { MosaicNote.normalizedTags($0.tags).isEmpty } }
    private var showingTags: Bool {
        tagOverview && !listLayout && filter.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && filter.tag == nil && !filter.favoritesOnly && !filter.recentlyViewedOnly && filter.category == nil && filter.since == nil && filter.before == nil
    }
    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 600
            let contentWidth = min(geometry.size.width, wide ? 900 : 440)
            let columns = wide ? min(4, max(2, Int((contentWidth - 28) / 187))) : 2
            let widthScale = max(0.01, (contentWidth - 40 - CGFloat(columns - 1) * 12) / CGFloat(columns) / 175)
            // Fit the reference's two group rows above the navigation capsule.
            // More groups and accessibility text sizes remain naturally scrollable.
            let heightScale = max(0.35, min(1, (geometry.size.height - 94 - 206 - 138) / 320))
            let artworkScale = wide || typeSize.isAccessibilitySize ? widthScale : min(widthScale, heightScale)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                searchBar
                tagBar
                if filter.since != nil || filter.before != nil {
                    HStack {
                        Text(filter.dateRangeLabel).font(MosaicFont.meta)
                        Button("Clear") { filter.applyDateRange(.anyTime) }.font(MosaicFont.label)
                        Spacer()
                    }.accessibilityIdentifier("activeDateFilter")
                }
                if filter.favoritesOnly { Label("Starred", systemImage: "star.fill").font(.caption) }
                if filter.recentlyViewedOnly { Text("Recently viewed").font(MosaicFont.meta) }
                if showingTags {
                    Text("Your groups").font(MosaicFont.panel).padding(.top, 8)
                    groupGrid(columns: columns, artworkScale: artworkScale)
                } else if notes.isEmpty {
                    ContentUnavailableView("No records found", systemImage: "magnifyingglass", description: Text("Try a different search or date range."))
                } else if listLayout {
                    LazyVStack(spacing: 12) { ForEach(notes) { note in noteLink(note, row: true) } }.padding(.top, 16)
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(0..<columns, id: \.self) { column in
                            LazyVStack(spacing: 12) {
                                ForEach(Array(notes.enumerated()).filter { $0.offset % columns == column }.map(\.element)) { note in noteLink(note, row: false) }
                            }.frame(maxWidth: .infinity)
                        }
                    }.padding(.top, 16)
                }
            }.padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 8).frame(maxWidth: contentWidth).frame(maxWidth: .infinity)
        }.contentMargins(.bottom, deletedID == nil ? 94 : 0, for: .scrollContent).scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively).background(MosaicTheme.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) { deletionFeedback }
        }
            .alert("Move to recently deleted?", isPresented: Binding(get: { deletingNote != nil }, set: { if !$0 { deletingNote = nil } })) {
                Button("Delete record", role: .destructive) {
                    if let note = deletingNote, store.update({ $0.trashNote(note.id) }) { deletedID = note.id }
                    deletingNote = nil
                }
                Button("Cancel", role: .cancel) { deletingNote = nil }
            } message: { Text("You can restore this record within 30 days.") }
            .sheet(item: $boarding) { AddToBoardSheet(note: $0) }
            .sheet(item: $tagging) { note in TagSheet(selected: note.tags, recent: store.archive.recentTags, available: store.archive.allTags) { store.tags($0, for: note) } }
            .sheet(isPresented: $showDateRange) { FindFilterSheet(filter: $filter) }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active, filter.dateRange != .anyTime { filter.applyDateRange(filter.dateRange) }
            }
            .onChange(of: store.archive.notes) { old, new in
                // A global tag rename keeps the same group open rather than stranding the user in an empty old tag.
                guard let selected = filter.tag, !new.contains(where: { $0.tags.contains { $0.caseInsensitiveCompare(selected) == .orderedSame } }) else { return }
                let oldIDs = Set(old.filter { $0.tags.contains { $0.caseInsensitiveCompare(selected) == .orderedSame } }.map(\.id))
                let remaining = new.filter { oldIDs.contains($0.id) }
                let oldOtherTags = Set(old.filter { oldIDs.contains($0.id) }.flatMap(\.tags).map { $0.lowercased() })
                let renamed = MosaicNote.normalizedTags(remaining.flatMap(\.tags)).filter { !oldOtherTags.contains($0.lowercased()) }
                if renamed.count == 1, remaining.count == oldIDs.count { filter.tag = renamed[0] }
            }
    }
    private func groupGrid(columns: Int, artworkScale: CGFloat) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
            ForEach(tags, id: \.self) { tag in
                Button { filter.tag = tag; tagOverview = false } label: {
                    FindGroupCard(title: tag, notes: store.archive.records(tag: tag), artworkScale: artworkScale)
                }.buttonStyle(.plain).accessibilityIdentifier("tag-group-\(tag)")
            }
            NavigationLink {
                UntaggedRecordsView(capture: capture)
            } label: { FindGroupCard(title: "Untagged", notes: untagged, untagged: true, artworkScale: artworkScale) }
                .buttonStyle(.plain).accessibilityIdentifier("tag-group-Untagged")
        }
    }
    private var searchBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image("HiFiFindSearch")
                TextField("Search ideas", text: $filter.query).font(MosaicFont.label).submitLabel(.search).accessibilityIdentifier("findSearch")
                if !filter.query.isEmpty { Button { filter.query = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Clear search") }
            }.padding(.horizontal, 16).frame(minHeight: 48).background(MosaicTheme.subtle, in: Capsule())
            Button { showDateRange = true } label: {
                Image("HiFiFindFilter").frame(width: 44, height: 44)
                    .overlay(alignment: .topTrailing) { if filter.since != nil || filter.before != nil || filter.recentlyViewedOnly || filter.favoritesOnly { Circle().fill(MosaicTheme.ink).frame(width: 7, height: 7).padding(5) } }
            }.accessibilityLabel("Filter records").accessibilityIdentifier("findFilter")

        }
    }
    private var tagBar: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Menu {
                        Button("All") { filter.tag = nil; tagOverview = true }
                        ForEach(tags, id: \.self) { tag in Button(tag) { filter.tag = tag; tagOverview = false } }
                        Divider()
                        Button("Clear filters") { filter = MosaicNoteFilter(); tagOverview = true }
                    } label: { TagChip(text: "All", selected: filter.tag == nil, filterStyle: true) }.accessibilityIdentifier("allTagsMenu")
                    ForEach(tags, id: \.self) { tag in
                        Button { filter.tag = tag; tagOverview = false } label: {
                            Text(tag).font(MosaicFont.label).padding(.horizontal, 12).padding(.vertical, 6)
                                .foregroundStyle(filter.tag?.caseInsensitiveCompare(tag) == .orderedSame ? .white : MosaicTheme.ink)
                                .background(filter.tag?.caseInsensitiveCompare(tag) == .orderedSame ? MosaicTheme.navigation : (filter.tag == nil ? MosaicTheme.subtle : MosaicTheme.tagColor(tag)), in: Capsule())
                                .frame(minHeight: 44)
                        }
                    }
                }.buttonStyle(.plain)
            }
            Button { listLayout = false; tagOverview = filter.tag == nil } label: { Image("HiFiFindGrid").padding(7).background(!listLayout ? MosaicTheme.subtle : .clear, in: Circle()).frame(width: 40, height: 44) }
                .accessibilityLabel("Grid view").accessibilityIdentifier("findGrid")
            Button { listLayout = true; tagOverview = false } label: { Image("HiFiFindList").padding(7).background(listLayout ? MosaicTheme.subtle : .clear, in: Circle()).frame(width: 40, height: 44) }
                .accessibilityLabel("List view").accessibilityIdentifier("findList")
        }
    }
    @ViewBuilder private var deletionFeedback: some View {
        if let deletedID {
            RecordUndoBanner {
                if store.update({ $0.restoreNote(deletedID) }) { self.deletedID = nil }
            }.padding(.horizontal, 20).padding(.bottom, FindBottomChrome.clearance)
        }
    }
    private func noteLink(_ note: MosaicNote, row: Bool) -> some View {
        NavigationLink { MosaicNoteDetailView(noteID: note.id, capture: capture, originTitle: filter.tag ?? "Find", onDeleted: { deletedID = $0 }) } label: {
            MosaicNoteCard(note: note, row: row, height: [238, 186, 148, 200][(notes.firstIndex(where: { $0.id == note.id }) ?? 0) % 4])
        }.buttonStyle(.plain).accessibilityIdentifier("note-\(note.id)")
            .contextMenu {
                Button { tagging = note } label: { Label("Edit tags", image: "ActionIconTag") }
                Button { store.favorite(note) } label: { Label(note.isFavorite == true ? "Remove favorite" : "Favorite record", image: "ActionIconStar") }
                Button("Add to board") { boarding = note }
                Button("Delete record", role: .destructive) { deletingNote = note }
                Button("Edit record") { capture(note, .direct) }
            }
    }
}

private struct FindGroupCard: View {
    @EnvironmentObject private var store: MosaicStore
    let title: String
    let notes: [MosaicNote]
    var untagged = false
    var artworkScale: CGFloat = 1
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if untagged {
                NotePaperPreview(title: notes.first?.title ?? "No untagged records")
                    .padding(.horizontal, 18).padding(.vertical, 16).frame(height: 154 * artworkScale).background(MosaicTheme.material)
            } else {
                groupPreview.frame(height: (title == "Shows" ? 135 : 160) * artworkScale).clipped()
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(untagged ? "Untagged ›" : title).font(MosaicFont.page).lineLimit(1)
                Text("\(notes.count) \(notes.count == 1 ? "record" : "records")").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)
            }.padding(12).frame(maxWidth: .infinity, minHeight: 69, alignment: .leading)
            if title == "Shows" && !untagged { Spacer(minLength: 25 * artworkScale) }
        }.background(MosaicTheme.canvas)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(MosaicTheme.line, lineWidth: 1))
            .foregroundStyle(MosaicTheme.ink)
    }
    @ViewBuilder private var groupPreview: some View {
        if !notes.contains(where: { $0.attachments.contains { [.photo, .screenshot, .drawing].contains($0.kind) } }), notes.contains(where: { $0.attachments.contains { $0.kind == .sample } }), ["poster", "colors", "shows"].contains(title.lowercased()) {
            HiFiGroupArtwork(tag: title)
        } else if title.caseInsensitiveCompare("Colors") == .orderedSame {
            VStack(spacing: 8) { mediaSlot(at: 0); mediaSlot(at: 1).frame(height: 38) }
                .padding(12).background(MosaicTheme.tagColor(title).opacity(0.18))
        } else {
            HStack(alignment: .bottom, spacing: 8) { mediaSlot(at: 0); mediaSlot(at: 1).frame(height: title == "Shows" ? 64 : 88) }
                .padding(12).background(MosaicTheme.tagColor(title).opacity(0.18))
        }
    }
    private func mediaSlot(at index: Int) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 15).fill(index == 0 ? MosaicTheme.placeholder : MosaicTheme.subtle)
            if notes.indices.contains(index) {
                HiFiRecordPreview(note: notes[index]).clipShape(RoundedRectangle(cornerRadius: 15))
            } else { Image("HiFiFindPlaceholder") }
        }.clipped()
    }
}

/// Kit images belong only to the two built-in examples, never to a user's attachment.
private enum UIKitSampleArtwork {
    static func asset(for note: MosaicNote) -> String? {
        guard note.attachments.contains(where: { $0.kind == .sample }),
              !note.attachments.contains(where: { [.photo, .screenshot, .drawing].contains($0.kind) }) else { return nil }
        switch note.title {
        case "Graduation show poster": return "UIKitGraduationPoster"
        case "Large type & whitespace": return "UIKitLargeTypeWhitespace"
        default: return nil
        }
    }
}

/// Preserve the Figma image viewport; the poster source includes surrounding phone UI.
private struct UIKitSampleImage: View {
    let asset: String
    var fit = false
    var body: some View {
        GeometryReader { geometry in
            if asset == "UIKitGraduationPoster" {
                let scale = fit ? min(geometry.size.width / 850, geometry.size.height / 814) : max(geometry.size.width / 850, geometry.size.height / 814)
                Image(asset).resizable()
                    .frame(width: 850 * scale, height: 1851 * scale)
                    .offset(x: (geometry.size.width - 850 * scale) / 2,
                            y: (geometry.size.height - 814 * scale) / 2 - 276 * scale)
            } else {
                Image(asset).resizable().aspectRatio(contentMode: fit ? .fit : .fill)
                    .frame(width: geometry.size.width, height: geometry.size.height).clipped()
            }
        }.clipped().allowsHitTesting(false)
    }
}

/// User media stays data-driven; only recognized built-in samples use UI Kit artwork.
struct HiFiRecordPreview: View {
    @EnvironmentObject private var store: MosaicStore
    let note: MosaicNote
    var showsText = false
    var fitSampleArtwork = false
    @State private var loadedImage: UIImage?
    private var attachment: MosaicAttachment? { note.attachments.first { [.photo, .screenshot, .drawing].contains($0.kind) } }
    private var mediaURL: URL? { attachment.flatMap { store.repository.mediaURL(for: $0) } }
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                MosaicTheme.subtle
                if let loadedImage {
                    Image(uiImage: loadedImage).resizable().scaledToFill().frame(width: geometry.size.width, height: geometry.size.height)
                } else if let asset = UIKitSampleArtwork.asset(for: note) {
                    UIKitSampleImage(asset: asset, fit: fitSampleArtwork)
                } else if showsText && attachment == nil && !note.attachments.contains(where: { $0.kind == .sample }) {
                    Text(note.text.isEmpty ? note.title : note.text).font(MosaicFont.meta).lineLimit(5).padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    Image("HiFiFindPlaceholder")
                }
            }.frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }.accessibilityHidden(true)
            .task(id: mediaURL) {
                guard let url = mediaURL else { loadedImage = nil; return }
                loadedImage = await Task.detached(priority: .userInitiated) {
                    UIImage(contentsOfFile: url.path)?.preparingThumbnail(of: CGSize(width: 1200, height: 1200))
                }.value
            }
    }
}

private struct HiFiGroupArtwork: View {
    let tag: String
    var body: some View {
        GeometryReader { geometry in
            let designHeight: CGFloat = tag.lowercased() == "shows" ? 135 : 160
            let scale = max(geometry.size.width / 175, geometry.size.height / designHeight)
            ZStack(alignment: .topLeading) {
                switch tag.lowercased() {
                case "poster":
                    Image("Record2FindPosterBackground").resizable().scaledToFill().frame(width:319,height:398).clipped().offset(x:-51,y:-123)
                    Image("Record2FindPosterForeground").resizable().frame(width:132,height:165)
                        .offset(y:-5).frame(width:76,height:128,alignment:.topLeading)
                        .clipShape(RoundedRectangle(cornerRadius:14)).offset(x:12,y:16)
                case "colors":
                    Image("Record2FindColorsBackground").resizable().scaledToFill().frame(width:175,height:312).clipped().offset(y:-101)
                    Image("Record2FindColorsForeground").resizable().frame(width:152,height:82)
                        .clipShape(RoundedRectangle(cornerRadius:14)).offset(x:12,y:16)
                default:
                    Image("Record2FindShowsBackground").resizable().scaledToFill().frame(width:246,height:440).clipped().offset(x:-53,y:-167)
                    Image("Record2FindShowsForeground").resizable().frame(width:142.47,height:253)
                        .offset(x:-61.57,y:-142).frame(width:76,height:95,alignment:.topLeading)
                        .clipShape(RoundedRectangle(cornerRadius:14)).offset(x:12,y:16)
                }
            }.frame(width:175,height:designHeight,alignment:.topLeading).clipped().scaleEffect(scale,anchor:.topLeading)
                .offset(x:(geometry.size.width-175*scale)/2,y:(geometry.size.height-designHeight*scale)/2)
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct NotePaperPreview: View {
    var title: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            RoundedRectangle(cornerRadius: 2).fill(MosaicTheme.line).frame(height: 3)
            RoundedRectangle(cornerRadius: 2).fill(MosaicTheme.line).frame(maxWidth: title == nil ? 29 : 78).frame(height: 3)
            if let title { Text(title).font(MosaicFont.text(12, "Bold", relativeTo: .caption)).lineLimit(3).padding(.top, 2) }
            Spacer(minLength: 0)
        }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(MosaicTheme.canvas, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(MosaicTheme.line, lineWidth: 1))
            .rotationEffect(.degrees(-3)).accessibilityHidden(true)
    }
}

struct UntaggedRecordsView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @State private var deletedID: UUID?
    let capture: (MosaicNote, CaptureEntry) -> Void
    private var notes: [MosaicNote] { store.archive.notes.filter { MosaicNote.normalizedTags($0.tags).isEmpty } }
    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 8) {
                Text("Untagged").font(MosaicFont.text(28, "Bold", relativeTo: .title))
                Text("\(notes.count) records").font(MosaicFont.meta)
            }.padding(.top, 20).padding(.bottom, 16).listRowSeparator(.hidden)
            if notes.isEmpty { ContentUnavailableView("No untagged records", systemImage: "tag", description: Text("Records without tags appear here.")) }
            ForEach(notes) { note in
                NavigationLink {
                    MosaicNoteDetailView(noteID: note.id, capture: capture, originTitle: "Untagged", onDeleted: { deletedID = $0 })
                } label: { UntaggedRecordRow(note: note) }
                    .buttonStyle(.plain).accessibilityIdentifier("untagged-note-\(note.id)")
                    .listRowInsets(EdgeInsets(top: 5, leading: 20, bottom: 5, trailing: 20))
                    .swipeActions { Button("Delete", role: .destructive) { if store.update({ $0.trashNote(note.id) }) { deletedID = note.id } } }
            }
        }.listStyle(.plain).scrollContentBackground(.hidden).background(MosaicTheme.canvas)
            .contentMargins(.bottom, deletedID == nil ? FindBottomChrome.clearance : 0, for: .scrollContent)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack(spacing: 4) {
                    Button { dismiss() } label: { Text("‹").frame(width: 44, height: 44).background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 12)) }.accessibilityLabel("Back")
                    Text("Find").font(MosaicFont.page); Spacer()
                }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8).background(MosaicTheme.canvas)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let deletedID { RecordUndoBanner { if store.update({ $0.restoreNote(deletedID) }) { self.deletedID = nil } }.padding(.horizontal, 20).padding(.bottom, FindBottomChrome.clearance) }
            }
    }
}

private struct UntaggedRecordRow: View {
    let note: MosaicNote
    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            NotePaperPreview().frame(width: 52, height: 72).padding(.top, 6)
            VStack(alignment: .leading, spacing: 4) {
                Text(note.title).font(MosaicFont.page).lineLimit(1)
                Text(note.text).font(MosaicFont.meta).lineLimit(2).frame(maxWidth: .infinity, minHeight: 38, alignment: .topLeading)
                Text(note.createdAt.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: "en_US")))).font(MosaicFont.text(12, relativeTo: .caption))
            }
        }.padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(MosaicTheme.ink)
    }
}

struct RecordUndoBanner: View {
    let undo: () -> Void
    var body: some View {
        HStack {
            Text("Moved to Recently deleted").font(MosaicFont.meta).frame(maxWidth: .infinity, alignment: .leading)
            Button("Undo", action: undo).font(MosaicFont.label).frame(minWidth: 44, minHeight: 44).accessibilityIdentifier("undoDeleteRecord")
        }.padding(.horizontal, 16).frame(minHeight: 56).foregroundStyle(.white).background(MosaicTheme.ink, in: RoundedRectangle(cornerRadius: 16))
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
                HStack(spacing: 12) { preview.frame(width: 108, height: 78).clipShape(RoundedRectangle(cornerRadius: 14)); Text(note.title).font(MosaicFont.label).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading) }
                    .padding(8).background(MosaicTheme.canvas, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(MosaicTheme.line))
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    preview.frame(height: max(70, height - 66)).clipped()
                    Text(note.title).font(MosaicFont.label).lineLimit(2).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
                }.background(MosaicTheme.canvas).clipShape(RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(MosaicTheme.line))
            }
        }.foregroundStyle(MosaicTheme.ink)
    }
    private var preview: some View { HiFiRecordPreview(note: note, showsText: true) }
}

struct MosaicNoteDetailView: View {
    @EnvironmentObject private var store: MosaicStore
    @StateObject private var audio = AudioService()
    @Environment(\.dismiss) private var dismiss
    @State private var deleting = false
    @State private var showingActions = false
    @State private var addingToBoard = false
    @State private var editingTags = false
    @State private var addedBoard: String?
    @State private var confirmedBoard: String?
    @State private var trackedView = false
    let noteID: UUID
    let capture: (MosaicNote, CaptureEntry) -> Void
    var originTitle: String? = nil
    var onDeleted: ((UUID) -> Void)? = nil
    private var note: MosaicNote? { store.archive.notes.first { $0.id == noteID } }
    var body: some View {
        ZStack {
            if let note {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        detailHeader(note)
                        if note.attachments.contains(where: { [.photo, .screenshot, .drawing, .sample].contains($0.kind) }) {
                            visualDetail(note)
                        } else {
                        Button("Add record") { showingActions = true }
                            .font(MosaicFont.label).padding(.horizontal, 27).frame(minHeight: 44)
                            .background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 12)).padding(.top, 12).padding(.bottom, 20)
                            .accessibilityIdentifier("recordActions")
                        Divider()
                        if !note.attachments.isEmpty { materials(note).padding(.top, 20).accessibilityIdentifier("recordMaterials") }
                        Text(note.createdAt.formatted(.dateTime.month(.abbreviated).day().year().locale(Locale(identifier: "en_US"))) + "  ·  " + note.createdAt.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute()))
                            .font(MosaicFont.meta).padding(.top, 26).padding(.bottom, 18)
                        Text(note.title).font(MosaicFont.text(28, "Bold", relativeTo: .title)).fixedSize(horizontal: false, vertical: true).padding(.bottom, 28)
                        StructuredNoteContent(note: note).frame(maxWidth: .infinity, alignment: .leading)
                        if !note.tags.isEmpty { TagFlow { ForEach(note.tags, id: \.self) { TagChip(text: $0) } }.padding(.top, 22) }
                        Button("Edit record") { capture(note, .direct) }.font(MosaicFont.label).padding(.horizontal, 16).frame(minHeight: 44)
                            .background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 12)).padding(.top, 40).padding(.bottom, 24).accessibilityIdentifier("editRecord")
                        }
                    }.padding(.horizontal, 20).padding(.top, 8).frame(maxWidth: 440).frame(maxWidth: .infinity)
                }.accessibilityHidden(showingActions || confirmedBoard != nil)
                if showingActions { recordActions(note) }
                if let confirmedBoard { boardConfirmation(confirmedBoard) }
            } else { ContentUnavailableView("Record removed", systemImage: "doc") }
        }.toolbar(.hidden, for: .navigationBar).preference(key: WireframeChromeHiddenKey.self, value: true)
            .alert("Move to recently deleted?", isPresented: $deleting) {
                Button("Delete record", role: .destructive) { if store.update({ $0.trashNote(noteID) }) { onDeleted?(noteID); dismiss() } }
                Button("Cancel", role: .cancel) {}
            } message: { Text("You can restore this record within 30 days.") }
            .sheet(isPresented: $addingToBoard, onDismiss: { if let addedBoard { confirmedBoard = addedBoard; self.addedBoard = nil } }) {
                if let note { AddToBoardSheet(note: note, completion: { addedBoard = $0 }) }
            }
            .sheet(isPresented: $editingTags) {
                if let note { TagSheet(selected: note.tags, recent: store.archive.recentTags, available: store.archive.allTags) { store.tags($0, for: note) } }
            }
            .navigationTitle("Record details").navigationBarTitleDisplayMode(.inline).background(MosaicTheme.canvas).onDisappear { audio.stopPlayback() }
            .onAppear {
                guard !trackedView, note != nil else { return }
                trackedView = true
                store.update { $0.markViewed(noteID) }
            }
    }
    private func detailHeader(_ note: MosaicNote) -> some View {
        HStack(spacing: 4) {
            Button { dismiss() } label: { Text("‹").font(MosaicFont.label).frame(width: 44, height: 44).background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 12)) }.accessibilityLabel("Back")
            Text(originTitle ?? (note.tags.isEmpty ? "Untagged" : note.tags[0])).font(MosaicFont.page).lineLimit(1)
            Spacer()
            Button { store.favorite(note) } label: { Image("FinalFindStar").frame(width: 44, height: 44).background(note.isFavorite == true ? MosaicTheme.line : .clear, in: Circle()) }
                .accessibilityLabel(note.isFavorite == true ? "Remove favorite" : "Favorite record").accessibilityIdentifier("favoriteRecord")
        }
    }
    private func visualDetail(_ note: MosaicNote) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HiFiRecordPreview(note: note, fitSampleArtwork: true).frame(height: 360).background(MosaicTheme.subtle)
                .clipShape(RoundedRectangle(cornerRadius: 20)).padding(.top, 16).accessibilityIdentifier("recordMaterials")
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 18) {
                    Text(note.title).font(MosaicFont.title).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    Button("Edit") { capture(note, .direct) }.font(MosaicFont.label).padding(.horizontal, 18).frame(minHeight: 44)
                        .background(MosaicTheme.subtle, in: Capsule()).overlay(Capsule().strokeBorder(MosaicTheme.line))
                        .accessibilityLabel("Edit record").accessibilityIdentifier("editRecord")
                }
                if !note.text.isEmpty || !(note.checklist ?? []).isEmpty || !(note.table ?? []).isEmpty { StructuredNoteContent(note: note) }
                if !note.tags.isEmpty {
                    TagFlow(spacing: 14) { ForEach(note.tags, id: \.self) { tag in
                        Text(tag).font(MosaicFont.label).padding(.horizontal, 16).padding(.vertical, 10)
                            .background(MosaicTheme.tagColor(tag).opacity(0.25), in: Capsule())
                            .overlay(Capsule().strokeBorder(MosaicTheme.tagColor(tag)))
                    } }
                }
                if note.attachments.contains(where: { $0.kind == .audio || $0.kind == .file }) { materials(note, auxiliaryOnly: true) }
                Button("Add to board") { addingToBoard = true }.font(MosaicFont.label).frame(maxWidth: .infinity, minHeight: 60)
                    .foregroundStyle(.white).background(MosaicTheme.action, in: Capsule()).padding(.top, 14).accessibilityIdentifier("addToBoard")
                Button("Add record") { showingActions = true }.font(MosaicFont.label).frame(minHeight: 44).accessibilityIdentifier("recordActions")
            }.padding(.top, 24).padding(.bottom, 24)
        }
    }
    private func materials(_ note: MosaicNote, auxiliaryOnly: Bool = false) -> some View {
        VStack(spacing: 12) {
            ForEach(note.attachments.filter { !auxiliaryOnly || $0.kind == .audio || $0.kind == .file }) { attachment in
                if attachment.kind == .audio, let url = store.repository.mediaURL(for: attachment) {
                    Button(audio.playingID == attachment.id ? "Stop playing" : "Play audio") { do { try audio.play(attachment, at: url) } catch { store.message = error.localizedDescription } }.frame(minHeight: 44)
                } else if attachment.kind == .file, let url = store.repository.mediaURL(for: attachment) {
                    ShareLink(item: url) { Label(attachment.label, systemImage: "doc").frame(minHeight: 44) }
                } else if let url = store.repository.mediaURL(for: attachment) {
                    AttachmentImage(url: url, label: attachment.label).frame(height: 300).clipShape(RoundedRectangle(cornerRadius: 16))
                } else {
                    RoundedRectangle(cornerRadius: 16).fill(MosaicTheme.placeholder).frame(height: 280).overlay { Image("HiFiFindPlaceholder") }.accessibilityLabel(attachment.label)
                }
            }
        }
    }
    private func recordActions(_ note: MosaicNote) -> some View {
        ZStack {
            Color.black.opacity(0.32).ignoresSafeArea().onTapGesture { showingActions = false }.accessibilityHidden(true)
            VStack(spacing: 12) {
                HStack {
                    Text("Add record").font(MosaicFont.panel); Spacer()
                    Button { showingActions = false } label: { Text("×").font(.title2).frame(width: 44, height: 44).background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 12)) }.accessibilityLabel("Close record actions")
                }.padding(.bottom, 8)
                actionButton("Add text") { showingActions = false; capture(note, .direct) }
                actionButton("Edit tags") { showingActions = false; editingTags = true }
                actionButton("Add to board") { showingActions = false; addingToBoard = true }.accessibilityIdentifier("addToBoard")
                actionButton("Delete record", destructive: true) { showingActions = false; deleting = true }
            }.padding(20).padding(.bottom, 20).frame(maxWidth: 334).background(MosaicTheme.canvas, in: RoundedRectangle(cornerRadius: 20))
                .shadow(color: .black.opacity(0.1), radius: 16, y: 10).padding(28)
                .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape) { showingActions = false }.accessibilityIdentifier("recordActionsDialog")
        }
    }
    private func actionButton(_ title: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(title, action: action).font(MosaicFont.label).frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(destructive ? .white : MosaicTheme.ink).background(destructive ? MosaicTheme.ink : MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 12))
    }
    private func boardConfirmation(_ title: String) -> some View {
        ZStack {
            Color.black.opacity(0.32).ignoresSafeArea().accessibilityHidden(true)
            VStack(spacing: 20) {
                Text("Added to board").font(MosaicFont.panel)
                Text("Added to \(title).").font(MosaicFont.label).foregroundStyle(MosaicTheme.muted).multilineTextAlignment(.center)
                Button(originTitle != nil ? "Back to Find" : "Done") { confirmedBoard = nil; if originTitle != nil { dismiss() } }
                    .font(MosaicFont.label).frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(.white).background(MosaicTheme.ink, in: RoundedRectangle(cornerRadius: 12)).padding(.top, 10)
                    .accessibilityIdentifier("finishAddToBoard")
            }.padding(20).frame(maxWidth: 310).background(MosaicTheme.canvas, in: RoundedRectangle(cornerRadius: 20)).padding(28)
        }
    }
}

private struct FindFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var filter: MosaicNoteFilter
    @State private var working = MosaicNoteFilter()
    @State private var showDates = false
    @State private var dateSelection: MosaicDateRange = .anyTime
    var body: some View {
        ViewThatFits(in: .vertical) {
            sheetContent
            ScrollView { sheetContent }.scrollBounceBehavior(.basedOnSize)
        }
        .presentationDetents([.height(showDates ? 380 : 290), .large]).presentationDragIndicator(.visible).presentationCornerRadius(24)
        .presentationBackground(showDates ? MosaicTheme.subtle : MosaicTheme.canvas)
        .onAppear { working = filter; dateSelection = filter.dateRange }
    }
    private var sheetContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(showDates ? "Date range" : "Filter records").font(MosaicFont.panel); Spacer()
                Button { dismiss() } label: { Image("FinalFindClose").frame(width: 44, height: 44) }.accessibilityLabel(showDates ? "Close date range" : "Close filters")
            }
            if showDates { dates } else { filters }
        }.padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 12).foregroundStyle(MosaicTheme.ink)
    }
    private var filters: some View {
        Group {
            Button { dateSelection = working.dateRange; showDates = true } label: {
                HStack {
                    Text("Date").font(MosaicFont.page); Spacer()
                    Text(working.dateRangeLabel).font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)
                    Image("FinalFindNext")
                }.padding(.horizontal, 14).frame(minHeight: 46).background(MosaicTheme.canvas, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MosaicTheme.line))
            }.buttonStyle(.plain).accessibilityIdentifier("chooseDateRange")
            Toggle("Recently viewed", isOn: $working.recentlyViewedOnly).accessibilityIdentifier("filterRecentlyViewed").modifier(FilterRowStyle())
            Toggle("Starred", isOn: $working.favoritesOnly).accessibilityIdentifier("filterStarred").modifier(FilterRowStyle())
            HStack(spacing: 12) {
                Button("Clear") { working.applyDateRange(.anyTime); working.recentlyViewedOnly = false; working.favoritesOnly = false; working.category = nil }.buttonStyle(MosaicButtonStyle())
                Button("Apply") { filter = working; dismiss() }.buttonStyle(MosaicButtonStyle(primary: true)).accessibilityIdentifier("applyRecordsFilter")
            }.padding(.top, 6)
        }
    }
    private var dates: some View {
        Group {
            Text("Choose when a record was created.").font(MosaicFont.label).foregroundStyle(MosaicTheme.muted).padding(.bottom, 10)
            ForEach(MosaicDateRange.allCases, id: \.self) { range in
                Button { dateSelection = range } label: {
                    HStack {
                        Text(range.rawValue).font(MosaicFont.label); Spacer()
                        if dateSelection == range { Image(systemName: "checkmark") }
                    }.padding(.horizontal, 14).frame(minHeight: 44)
                        .background(dateSelection == range ? MosaicTheme.material : MosaicTheme.canvas, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(dateSelection == range ? MosaicTheme.ink : MosaicTheme.line, lineWidth: 1))
                }.buttonStyle(.plain).accessibilityIdentifier("dateRange-\(range.rawValue)").accessibilityAddTraits(dateSelection == range ? .isSelected : [])
            }
            HStack(spacing: 12) {
                Button("Cancel") { showDates = false }.buttonStyle(MosaicButtonStyle())
                Button("Apply") { working.applyDateRange(dateSelection); showDates = false }.buttonStyle(MosaicButtonStyle(primary: true)).accessibilityIdentifier("applyDateRange")
            }.padding(.top, 18)
        }
    }
}

private struct FilterRowStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.font(MosaicFont.page).tint(MosaicTheme.ink).padding(.horizontal, 14).frame(minHeight: 46)
            .background(MosaicTheme.canvas, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(MosaicTheme.line))
    }
}
