import SwiftUI

struct RecordHomeView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var entryLab = false
    @State private var choosingHomeTags = false
    @State private var pendingCapture: CaptureSession?
    @State private var headerHeight: CGFloat = 254
    let capture: (MosaicNote, CaptureEntry) -> Void
    let showOverview: () -> Void

    private var greeting: String {
        let name = store.archive.profile?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "Hi,Gavin!" : "Hi,\(name)!"
    }

    // These are the original pixel artwork layers from frame 823:7515, not redrawn shapes.
    // Coordinates describe decoration within the mosaic only; the surrounding page uses flow layout.
    private struct PixelLayer {
        let slot: Int
        let asset: String
        let x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat
    }
    private let layers: [PixelLayer] = [
        .init(slot:0,asset:"PixelSurfaceNote8PxGrid",x:16,y:426,width:128,height:104),
        .init(slot:0,asset:"PixelSurfaceNote8PxGrid1",x:32,y:530,width:8,height:8),
        .init(slot:0,asset:"PixelSurfaceNote8PxGrid1",x:144,y:507,width:8,height:8),
        .init(slot:0,asset:"PixelSurfaceNote8PxGrid1",x:128,y:418,width:8,height:8),
        .init(slot:0,asset:"PixelSurfaceNote8PxGrid1",x:88,y:410,width:8,height:8),
        .init(slot:-1,asset:"AddRecordPixelMosaic",x:146,y:394,width:119,height:115),
        .init(slot:1,asset:"CategoryIdeas",x:273,y:413,width:112,height:104),
        .init(slot:1,asset:"PixelSurfaceIdeas8PxGrid",x:369,y:509,width:8,height:8),
        .init(slot:1,asset:"PixelSurfaceIdeas8PxGrid",x:265,y:493,width:8,height:8),
        .init(slot:1,asset:"PixelSurfaceIdeas8PxGrid",x:361,y:517,width:8,height:8),
        .init(slot:2,asset:"CategoryTravel",x:49,y:544,width:149,height:111),
        .init(slot:2,asset:"PixelSurfaceVasual8PxGrid",x:163,y:531,width:8,height:8),
        .init(slot:4,asset:"PixelSurfacePainting8PxGrid",x:52,y:637,width:8,height:8),
        .init(slot:4,asset:"PixelSurfacePainting8PxGrid",x:44,y:629,width:8,height:8),
        .init(slot:2,asset:"PixelSurfaceVasual8PxGrid",x:43,y:610,width:8,height:8),
        .init(slot:2,asset:"PixelSurfaceVasual8PxGrid1",x:35,y:587,width:8,height:8),
        .init(slot:2,asset:"PixelSurfaceVasual8PxGrid2",x:27,y:547,width:160,height:96),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid",x:204,y:525,width:152.5,height:120),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:332,y:637,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:340,y:629,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:348,y:637,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:340,y:581,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:332,y:589,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:196,y:557,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:340,y:605,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:332,y:597,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:356,y:589,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:348,y:597,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:348,y:589,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:340,y:589,width:8,height:8),
        .init(slot:3,asset:"PixelSurfaceReading8PxGrid1",x:332,y:581,width:8,height:8),
        .init(slot:4,asset:"PixelSurfaceFeelings8PxGrid",x:20,y:653,width:159.563,height:104),
        .init(slot:4,asset:"PixelSurfacePainting8PxGrid",x:164,y:661,width:8,height:8),
        .init(slot:4,asset:"PixelSurfacePainting8PxGrid",x:172,y:653,width:8,height:8),
        .init(slot:4,asset:"PixelSurfacePainting8PxGrid",x:36,y:645,width:8,height:8),
        .init(slot:4,asset:"PixelSurfacePainting8PxGrid",x:179,y:704,width:8,height:8),
        .init(slot:4,asset:"PixelSurfacePainting8PxGrid",x:142,y:749,width:8,height:8),
        .init(slot:4,asset:"PixelSurfacePainting8PxGrid",x:28,y:749,width:8,height:8),
        .init(slot:4,asset:"PixelSurfacePainting8PxGrid",x:84,y:757,width:8,height:8),
        .init(slot:5,asset:"PixelSurfacePainting8PxGrid1",x:196,y:663,width:184,height:96),
        .init(slot:5,asset:"PixelSurfacePainting8PxGrid2",x:372,y:639,width:8,height:8),
        .init(slot:5,asset:"PixelSurfacePainting8PxGrid2",x:188,y:735,width:8,height:8),
        .init(slot:5,asset:"PixelSurfacePainting8PxGrid2",x:372,y:751,width:8,height:8),
        .init(slot:5,asset:"PixelSurfacePainting8PxGrid2",x:308,y:648,width:8,height:8)
    ]
    private let slots: [(x:CGFloat,y:CGFloat,w:CGFloat,h:CGFloat,labelY:CGFloat,ax:CGFloat,ay:CGFloat)] = [
        (16,426,128,104,454,31,497), (273,413,112,104,443,295,492),
        (27,547,171,108,572,69,611), (204,525,152.5,120,561,218,604),
        (20,653,166,112,684,39,727), (194,663,188,96,688,225,726)
    ]

    var body: some View {
        GeometryReader { viewport in
            let wide = viewport.size.width >= 700
            let compact = viewport.size.height < 760 && !typeSize.isAccessibilitySize
            let navigationClearance: CGFloat = 104
            ScrollView {
                if wide {
                    let panelWidth = min(480, viewport.size.width - 372)
                    HStack(alignment: .top, spacing: 24) {
                        header(compact: compact).frame(width: 300)
                        categoryPanel(width: panelWidth, availableHeight: viewport.size.height - navigationClearance - 48)
                            .clipShape(RoundedRectangle(cornerRadius: 32))
                    }.padding(24).padding(.bottom, navigationClearance)
                        .frame(maxWidth: 900).frame(maxWidth: .infinity)
                } else {
                    let width = min(viewport.size.width, 440)
                    VStack(spacing: 0) {
                        header(compact: compact)
                            .background(GeometryReader { proxy in Color.clear.preference(key: HomeHeaderHeightKey.self, value: proxy.size.height) })
                        categoryPanel(width: width, availableHeight: viewport.size.height - headerHeight - navigationClearance)
                    }.frame(width: width).background(MosaicTheme.dark)
                        .padding(.bottom, navigationClearance).background(.white)
                        .frame(maxWidth: .infinity, minHeight: viewport.size.height, alignment: .top)
                }
            }.scrollBounceBehavior(.basedOnSize)
                .background(wide ? MosaicTheme.dark : .white, ignoresSafeAreaEdges: [])
                .onPreferenceChange(HomeHeaderHeightKey.self) { if $0 > 0 { headerHeight = ceil($0) } }
                .overlay(alignment: .top) {
                    MosaicTheme.dark.frame(height: viewport.safeAreaInsets.top)
                        .offset(y: -viewport.safeAreaInsets.top).allowsHitTesting(false).accessibilityHidden(true)
                }
        }.background(MosaicTheme.dark.ignoresSafeArea(edges: [.top, .leading, .trailing]))
            .toolbar(.hidden, for: .navigationBar)
            .preference(key: MosaicDarkHeaderKey.self, value: 1)
            .sheet(isPresented: $choosingHomeTags) { HomeTagsSheet().preferredColorScheme(.light) }
            .sheet(isPresented: $entryLab, onDismiss: {
                if let pendingCapture { self.pendingCapture = nil; capture(pendingCapture.note, pendingCapture.entry) }
            }) { EntryLabView { note, entry in pendingCapture = CaptureSession(note: note, entry: entry); entryLab = false }.preferredColorScheme(.light) }
    }

    @ViewBuilder private func categoryPanel(width: CGFloat, availableHeight: CGFloat) -> some View {
        let widthScale = (width - 20) / 402
        let heightScale = (availableHeight - 74) / 374
        let scale = typeSize.isAccessibilitySize ? widthScale : max(0.66, min(widthScale, heightScale))
        if typeSize.isAccessibilitySize {
            accessibleCategoryPanel(width: width)
        } else {
        VStack(spacing: 0) {
            Capsule().fill(Color(white: 0.66)).frame(width: 60, height: 6).padding(.top, 12).padding(.bottom, 12).accessibilityHidden(true)
            ZStack(alignment: .topLeading) {
                ForEach(Array(layers.enumerated()), id: \.offset) { _, layer in
                    if layer.slot < store.archive.visibleHomeTags.count {
                        Image("Record2Home" + layer.asset).resizable().scaledToFit()
                            .frame(width: layer.width * scale, height: layer.height * scale)
                            .position(x: (layer.x + layer.width / 2) * scale, y: (layer.y - 394 + layer.height / 2) * scale)
                            .accessibilityHidden(true).allowsHitTesting(false)
                    }
                }
                ForEach(Array(store.archive.visibleHomeTags.enumerated()), id: \.element) { index, tag in
                    bubble(tag, slot: index, scale: scale)
                }
                Button { capture(MosaicNote(), .direct) } label: {
                    VStack(spacing: 8 * scale) {
                        Image("Record2HomeIconPlus").resizable().scaledToFit().frame(width: 24 * scale, height: 24 * scale)
                        Text("Add record").font(MosaicFont.text(max(13,15 * scale), "Medium", relativeTo: .subheadline))
                    }.frame(width: 115 * scale, height: 115 * scale).contentShape(Rectangle())
                }.buttonStyle(.plain).position(x: 203.5 * scale, y: 57.5 * scale)
                    .accessibilityIdentifier("newNote")
                    .contextMenu {
                        Button("Quick capture demo") { entryLab = true }.accessibilityIdentifier("entryLab")
                        Button("Try the Figma example") { capture(MosaicNote(text: "Their gestures feel so natural. I want to use them in my next figure drawing.", tags: ["Street observation", "Drawing reference"], attachments: [.init(kind: .sample, filename: "")]), .sample) }.accessibilityIdentifier("sampleFlow")
                    }
            }.frame(width: 402 * scale, height: 374 * scale)
                .frame(maxWidth: .infinity)
            if store.archive.visibleHomeTags.isEmpty {
                Text("Choose your home tags to see their records here.").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted).padding(.horizontal, 20)
            }
            HStack(spacing: 12) {
                NavigationLink { AllRecordTagsView(capture: capture) } label: { Label("All tags", systemImage: "tag").frame(minHeight: 44).contentShape(Rectangle()) }.accessibilityIdentifier("allHomeTags")
                Button { choosingHomeTags = true } label: { Label("Edit home tags", systemImage: "slider.horizontal.3").frame(minHeight: 44).contentShape(Rectangle()) }.accessibilityIdentifier("editHomeTags")
            }.font(MosaicFont.meta).buttonStyle(.plain).padding(.horizontal, 16)
        }.foregroundStyle(MosaicTheme.ink).frame(width: width)
            .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36))
        }
    }

    // Large accessibility text has a natural reading order and scrolls instead of
    // shrinking its labels into the fixed pixel artwork composition.
    private func accessibleCategoryPanel(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { capture(MosaicNote(), .direct) } label: {
                Label("Add record", systemImage: "plus").frame(maxWidth: .infinity, minHeight: 44).padding(16).contentShape(Rectangle())
            }.background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 20)).accessibilityIdentifier("newNote")
            ForEach(store.archive.visibleHomeTags, id: \.self) { tag in
                NavigationLink { TagRecordsView(tag: tag, capture: capture) } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(tag).font(MosaicFont.page).fixedSize(horizontal: false, vertical: true)
                        Text("\(store.archive.records(tag: tag).count) records").font(MosaicFont.body)
                    }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).padding(16).contentShape(Rectangle())
                }.background(MosaicTheme.tagColor(tag).opacity(0.4), in: RoundedRectangle(cornerRadius: 20))
                    .accessibilityIdentifier("home-tag-\(tag)").accessibilityLabel("\(tag), \(store.archive.records(tag: tag).count) records")
            }
            NavigationLink { AllRecordTagsView(capture: capture) } label: {
                Label("All tags", systemImage: "tag").frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).padding(.vertical, 8).contentShape(Rectangle())
            }.accessibilityIdentifier("allHomeTags")
            Button { choosingHomeTags = true } label: {
                Label("Edit home tags", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).padding(.vertical, 8).contentShape(Rectangle())
            }.accessibilityIdentifier("editHomeTags")
        }.font(MosaicFont.body).buttonStyle(.plain).foregroundStyle(MosaicTheme.ink)
            .padding(20).frame(width: width)
            .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36))
    }

    private func header(compact: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Button(action: showOverview) {
                    HStack(spacing: 10) {
                        Group {
                            if let avatar = store.archive.profile?.avatar, let url = store.repository.mediaURL(for: avatar) {
                                AttachmentImage(url: url, label: "Profile photo")
                            } else { Image("Record2HomeEllipse1").resizable().scaledToFill() }
                        }.frame(width: 27, height: 27).clipShape(Circle())
                        Text(greeting).font(MosaicFont.meta).lineLimit(1).minimumScaleFactor(0.8)
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Record overview").accessibilityValue(greeting)
                    .accessibilityHint("Opens your records, activity and recent notes from the left.").accessibilityIdentifier("homeOverview")
                Spacer(minLength: 8)
                NavigationLink { DraftsView(capture: capture) } label: {
                    HStack(spacing: 5) { Image("Record2HomeIconDrafts").resizable().scaledToFit().frame(width: 16, height: 16); Text("Drafts").font(MosaicFont.meta) }
                        .frame(width: 80, height: 28).background(Color(white: 0.22), in: Capsule()).frame(height: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("homeDrafts").accessibilityLabel("Drafts")
                    .accessibilityValue("\(store.archive.allDrafts.count) unfinished records")
                NavigationLink { DataPrivacyView() } label: { Image("Record2HomeIconSettings").resizable().scaledToFit().frame(width: 22, height: 22).frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("Settings").accessibilityIdentifier("homeSettings")
            }.padding(.top, 4)
            TimelineView(.periodic(from: .now, by: 60)) { context in
                VStack(spacing: 4) {
                    Text(String(Calendar.current.component(.day, from: context.date)))
                        .font(MosaicFont.text(compact ? 48 : 64, "Bold", relativeTo: .largeTitle))
                    Text(context.date.formatted(.dateTime.month(.wide).locale(Locale(identifier: "en_US"))) + "  |  " + context.date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "en_US"))))
                        .font(compact ? MosaicFont.label : MosaicFont.body)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }.frame(maxWidth: .infinity).padding(.bottom, 10)
            Rectangle().fill(Color(white: 0.13)).frame(height: 1)
            Text("A falling leaf holds the turning world and its quiet thoughts.")
                .font(compact ? MosaicFont.label : MosaicFont.body).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 12)
            Text("— Jun 12, 2020").font(MosaicFont.date).frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 8).padding(.bottom, 12)
        }.foregroundStyle(.white).padding(.horizontal, 20).background(MosaicTheme.dark)
    }

    private func bubble(_ tag: String, slot: Int, scale: CGFloat) -> some View {
        let box = slots[slot]
        let count = store.archive.records(tag: tag).count
        return NavigationLink { TagRecordsView(tag: tag, capture: capture) } label: {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 2 * scale) {
                    Text(tag).font(MosaicFont.text(max(14,17 * scale), "Bold", relativeTo: .headline))
                        .lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.75)
                    Text("\(count) \(count == 1 ? "record" : "records")").font(MosaicFont.text(max(12,13 * scale), relativeTo: .caption)).lineLimit(1)
                }.frame(width: (box.w - 12) * scale, height: 52 * scale)
                    .position(x: (box.w / 2 + (slot == 2 ? 10 : 0)) * scale, y: (box.labelY - box.y + 24) * scale)
                Image("Record2HomeArrow").resizable().scaledToFit().frame(width: 16 * scale, height: 16 * scale)
                    .frame(width: 20 * scale, height: 20 * scale).background(.white.opacity(0.35), in: Circle())
                    .position(x: (box.ax - box.x + 10) * scale, y: (box.ay - box.y + 10) * scale)
            }.frame(width: box.w * scale, height: box.h * scale).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .position(x: (box.x + box.w / 2) * scale, y: (box.y - 394 + box.h / 2) * scale)
            .accessibilityIdentifier("home-tag-\(tag)").accessibilityLabel("\(tag), \(count) records")
    }
}

private struct HomeHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct DraftsView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @State private var discarding: MosaicNote?
    let capture: (MosaicNote, CaptureEntry) -> Void
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:19) {
                Text("Unfinished records").font(MosaicFont.body).foregroundStyle(MosaicTheme.muted)
                LazyVStack(spacing:11) {
                    ForEach(store.archive.allDrafts) { draft in
                        Button { capture(draft,.direct) } label: {
                            HStack(spacing:14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius:15).fill(MosaicTheme.placeholder)
                                    if let attachment = draft.attachments.first(where: { [.photo,.screenshot,.drawing].contains($0.kind) }), let url = store.repository.mediaURL(for:attachment) {
                                        AttachmentImage(url:url,label:attachment.label)
                                    } else { Image("DraftPlaceholder").accessibilityHidden(true) }
                                }.frame(width:106,height:82).clipShape(RoundedRectangle(cornerRadius:15))
                                VStack(alignment:.leading,spacing:6) {
                                    Text(draft.title).font(MosaicFont.page).lineLimit(1)
                                    Text("Draft").font(MosaicFont.meta).padding(.horizontal,7).frame(height:22).overlay(Capsule().stroke(Color(white:0.64),lineWidth:1))
                                    HStack(spacing:8) { Text("Continue editing").font(MosaicFont.label); Image("Record2DraftIconContinueEditing").accessibilityHidden(true) }.foregroundStyle(MosaicTheme.muted)
                                }.frame(maxWidth:.infinity,alignment:.leading)
                            }.padding(10).frame(minHeight:104).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:18))
                        }.buttonStyle(.plain).accessibilityIdentifier("draft-\(draft.id)")
                            .accessibilityLabel("Continue editing \(draft.title)")
                            .contextMenu { Button("Discard draft",role:.destructive) { discarding=draft } }
                    }
                }
                if store.archive.allDrafts.isEmpty {
                    VStack(alignment:.leading,spacing:8) {
                        Text("No drafts yet").font(MosaicFont.page)
                        Text("Unfinished records are saved automatically. You can continue them here.").font(MosaicFont.body).foregroundStyle(MosaicTheme.muted)
                    }.padding(20).frame(maxWidth:.infinity,alignment:.leading).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:18))
                }
            }.padding(.horizontal,20).padding(.top,24).padding(.bottom,24).frame(maxWidth:560).frame(maxWidth:.infinity).foregroundStyle(MosaicTheme.ink)
        }.scrollBounceBehavior(.basedOnSize)
            .frame(maxWidth: .infinity).background(.white)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32))
            .safeAreaInset(edge:.top,spacing:0) {
            HStack {
                Button { dismiss() } label: { Image("Record2DraftIconBack").frame(width:44,height:44) }.accessibilityLabel("Back")
                Spacer(); Text("Drafts").font(MosaicFont.page); Spacer(); Color.clear.frame(width:44,height:44)
            }.foregroundStyle(.white).padding(.horizontal,8).padding(.top,8).padding(.bottom,16).background(MosaicTheme.dark)
        }.background(MosaicTheme.dark.ignoresSafeArea(edges: .top)).toolbar(.hidden,for:.navigationBar).preference(key:WireframeChromeHiddenKey.self,value:true)
            .preference(key:MosaicDarkHeaderKey.self,value:3)
            .alert("Discard draft?",isPresented:Binding(get:{discarding != nil},set:{if !$0 {discarding=nil}})) {
                Button("Discard draft",role:.destructive) { if let discarding { _ = store.discardDraft(id:discarding.id) }; discarding=nil }
                Button("Cancel",role:.cancel) { discarding=nil }
            } message: { Text("Only unfinished changes will be removed. Any saved record is kept.") }
    }
}

struct TagRecordsView: View {
    @EnvironmentObject private var store: MosaicStore
    let tag: String
    let capture: (MosaicNote, CaptureEntry) -> Void
    private var notes: [MosaicNote] { store.archive.records(tag: tag) }
    var body: some View {
        List {
            Button { capture(MosaicNote(tags: [tag]), .direct) } label: { Label("Add record", systemImage: "plus") }
                .accessibilityIdentifier("tagNewNote")
            Text("\(notes.count) records").font(MosaicFont.meta)
            if notes.isEmpty { ContentUnavailableView("No records yet", systemImage: "tag", description: Text("Records saved with this tag appear here.")) }
            ForEach(notes) { note in
                NavigationLink { MosaicNoteDetailView(noteID: note.id, capture: capture) } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(note.title).lineLimit(3).foregroundStyle(MosaicTheme.ink)
                        Text(note.createdAt, format: .dateTime.month().day()).font(.caption).foregroundStyle(.secondary)
                    }
                }.accessibilityIdentifier("tag-record-\(note.id)")
            }
        }.wireframePage(tag)
    }
}

struct AllRecordTagsView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var query = ""
    let capture: (MosaicNote, CaptureEntry) -> Void
    var body: some View {
        List {
            TextField("Search tags", text: $query).accessibilityIdentifier("allTagsSearch")
            if store.archive.allTags.isEmpty { Text("Add a tag when saving your first record.").foregroundStyle(.secondary) }
            ForEach(store.archive.allTags.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }, id: \.self) { tag in
                NavigationLink { TagRecordsView(tag: tag, capture: capture) } label: {
                    HStack { Text(tag); Spacer(); Text("\(store.archive.records(tag: tag).count) records").font(MosaicFont.meta).foregroundStyle(.secondary) }
                }
            }
        }.wireframePage("All tags")
    }
}

struct HomeTagsSheet: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @State private var chosen: [String] = []
    @State private var query = ""
    private var tags: [String] { store.archive.allTags.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) } }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Choose up to 6 tags for your home screen. Other tags and records stay in All tags.").font(.subheadline).foregroundStyle(.secondary)
                    Text("\(chosen.count) of 6 selected").accessibilityIdentifier("homeTagsCount")
                    TextField("Search tags", text: $query).accessibilityIdentifier("homeTagsSearch")
                }
                Section {
                    ForEach(tags, id: \.self) { tag in
                        let selected = chosen.contains(tag)
                        Button {
                            if selected { chosen.removeAll { $0 == tag } }
                            else if chosen.count < MosaicArchive.homeTagLimit { chosen.append(tag) }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                Text(tag).foregroundStyle(MosaicTheme.ink)
                                Spacer()
                                Text("\(store.archive.records(tag: tag).count)").foregroundStyle(.secondary)
                            }.frame(minHeight: 32)
                        }.disabled(!selected && chosen.count >= MosaicArchive.homeTagLimit)
                            .accessibilityIdentifier("home-select-\(tag)")
                            .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                if store.archive.allTags.isEmpty { Text("Create tags when saving a record or in Profile → Tag management.") }
            }.navigationTitle("Home tags").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { if store.update({ $0.setHomeTags(chosen) }) { dismiss() } }
                            .accessibilityIdentifier("saveHomeTags")
                    }
                }
        }.onAppear { chosen = store.archive.visibleHomeTags }.presentationDragIndicator(.visible)
    }
}


struct HomeOverviewDrawer: View {
    @Binding var isPresented: Bool
    let browse: (WorkspaceTab) -> Void
    let openRecord: (UUID) -> Void
    let showRecent: () -> Void
    let showTrends: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var dragOffset: CGFloat = 0
    @State private var suppressActionsUntil = Date.distantPast
    private func navigate(_ action: () -> Void) {
        guard Date() >= suppressActionsUntil else { return }
        close(); action()
    }
    private func close() { isPresented = false }
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment:.leading) {
                if isPresented {
                    Button(action:close) { Color.black.opacity(0.32).ignoresSafeArea() }
                        .buttonStyle(.plain).accessibilityLabel("Dismiss overview")
                        .accessibilityIdentifier("overviewBackdrop").transition(.opacity)
                    FinalOverviewContent(close:close, browse:{ tab in navigate { browse(tab) } }, openRecord:{ id in navigate { openRecord(id) } }, showRecent:{ navigate(showRecent) }, showTrends:{ navigate(showTrends) })
                        .frame(width:min(geometry.size.width * 338 / 402,380),height:geometry.size.height)
                        .background(MosaicTheme.canvas.ignoresSafeArea())
                        .clipShape(UnevenRoundedRectangle(bottomTrailingRadius:32,topTrailingRadius:32))
                        .offset(x:min(0,dragOffset))
                        .simultaneousGesture(DragGesture(minimumDistance:24)
                            .updating($dragOffset) { value,state,_ in
                                if value.translation.width < -abs(value.translation.height) { state=value.translation.width }
                            }.onChanged { value in
                                // A horizontal dismiss gesture must not also activate a row beneath the finger.
                                if value.translation.width < -abs(value.translation.height) { suppressActionsUntil = Date().addingTimeInterval(0.35) }
                            }.onEnded { value in
                                if value.translation.width < -80 && -value.translation.width > abs(value.translation.height) { close() }
                            })
                        .accessibilityElement(children:.contain).accessibilityAddTraits(.isModal)
                        .accessibilityAction(.escape,close).accessibilityIdentifier("overviewDrawer")
                        .transition(.move(edge:.leading))
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                .animation(reduceMotion ? nil : .easeOut(duration:0.22),value:isPresented)
        }.allowsHitTesting(isPresented)
    }
}

private struct FinalOverviewContent: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dynamicTypeSize) private var typeSize
    let close: () -> Void
    let browse: (WorkspaceTab) -> Void
    let openRecord: (UUID) -> Void
    let showRecent: () -> Void
    let showTrends: () -> Void
    private let calendar = Calendar.current
    private var recent: [MosaicNote] { store.archive.notes.sorted { $0.createdAt > $1.createdAt } }
    private var sevenDaysCount: Int { store.archive.notes.filter { $0.createdAt >= calendar.date(byAdding:.day,value:-6,to:calendar.startOfDay(for:.now))! && $0.createdAt <= .now }.count }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:0) {
                HStack {
                    Text(store.archive.profile?.name.isEmpty == false ? store.archive.profile!.name : "Gavin").font(MosaicFont.page).lineLimit(1)
                    Spacer(minLength:8)
                    Button(action:close) { Text("×").font(MosaicFont.text(23)).frame(width:40,height:40).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:12)).frame(width:44,height:44) }
                        .accessibilityLabel("Close overview").accessibilityIdentifier("closeHomeOverview")
                }.padding(.horizontal,4).padding(.bottom,18)
                Text("Record overview").mosaicTypography(.pageTitle).padding(.horizontal,4).padding(.bottom,22)
                Button { browse(.find) } label: {
                    HStack(spacing:16) {
                        Text("\(store.archive.notes.count)").font(MosaicFont.text(48,"Bold",relativeTo:.largeTitle)).minimumScaleFactor(0.5).lineLimit(1)
                        Text("All records ↗").font(MosaicFont.label)
                        Spacer(minLength:0)
                    }.foregroundStyle(.white).padding(16).frame(maxWidth:.infinity,minHeight:104,alignment:.leading)
                        .background(Color(white:0.25),in:RoundedRectangle(cornerRadius:18))
                }.accessibilityIdentifier("overviewAllRecords")
                ViewThatFits(in:.horizontal) {
                    HStack(spacing:0) { boardStat; recentStat }
                    VStack(alignment:.leading,spacing:0) { boardStat; recentStat }
                }.padding(.vertical,10)
                Divider().overlay(MosaicTheme.line)
                HStack {
                    Text("Daily activity").font(MosaicFont.panel)
                    Spacer(minLength:4)
                    Button(action:showTrends) { Text("Trends ›").font(MosaicFont.label).padding(.horizontal,12).frame(height:36).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:12)).frame(minHeight:44) }
                        .accessibilityIdentifier("overviewTrends")
                }.padding(.horizontal,4).padding(.top,10).padding(.bottom,20)
                activity.padding(.horizontal,4)
                Divider().overlay(MosaicTheme.line).padding(.top,24).padding(.bottom,16)
                Text("Recent records").font(MosaicFont.panel).padding(.horizontal,4).padding(.bottom,8)
                if recent.isEmpty {
                    Text("Your saved records will appear here.").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted).padding(.vertical,20)
                }
                ForEach(recent.prefix(3)) { note in
                    Button { openRecord(note.id) } label: {
                        HStack(spacing:12) {
                            VStack(spacing:0) {
                                Text(note.createdAt.formatted(.dateTime.day())).font(MosaicFont.page)
                                Text(note.createdAt.formatted(.dateTime.month(.abbreviated).locale(Locale(identifier:"en_US")))).font(MosaicFont.text(11,relativeTo:.caption2))
                            }.frame(width:36)
                            Text(note.title).font(MosaicFont.label).lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)
                            Text("›").font(MosaicFont.text(22)).frame(width:32,height:32).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:10))
                        }.frame(minHeight:58).contentShape(Rectangle())
                    }.accessibilityIdentifier("overview-record-\(note.id)")
                }
            }.padding(.horizontal,20).padding(.top,8).padding(.bottom,24)
        }.buttonStyle(.plain).background(MosaicTheme.canvas)
    }
    private var boardStat: some View {
        Button { browse(.boards) } label: { Text("\(store.archive.visibleBoards.count)  Boards").font(MosaicFont.body).frame(maxWidth:.infinity,minHeight:44,alignment:.leading).contentShape(Rectangle()) }.accessibilityIdentifier("overviewBoards")
    }
    private var recentStat: some View {
        Button(action:showRecent) { Text("\(sevenDaysCount)  Last 7 days").font(MosaicFont.body).frame(maxWidth:.infinity,minHeight:44,alignment:.leading).contentShape(Rectangle()) }.accessibilityIdentifier("overviewRecent")
    }
    private var activity: some View {
        let today=calendar.startOfDay(for:Date())
        let start=calendar.date(byAdding:.day,value:-90,to:today)!
        let grouped=Dictionary(grouping:store.archive.notes,by:{calendar.startOfDay(for:$0.createdAt)})
        let counts=grouped.mapValues(\.count)
        let total=counts.filter {$0.key >= start && $0.key <= today}.values.reduce(0,+)
        return VStack(alignment:.leading,spacing:14) {
            HStack(alignment:.top,spacing:5) {
                ForEach(0..<13,id:\.self) { week in
                    VStack(spacing:5) {
                        ForEach(0..<7,id:\.self) { day in
                            let date=calendar.date(byAdding:.day,value:week * 7 + day,to:start)!
                            let count=counts[date,default:0]
                            RoundedRectangle(cornerRadius:3).fill(activityColor(grouped[date,default:[]])).frame(maxWidth:.infinity).frame(height:15)
                                .accessibilityLabel(date.formatted(.dateTime.month().day()) + ", \(count) records")
                        }
                    }
                }
            }.accessibilityElement(children:.ignore).accessibilityLabel("Daily recording activity. \(total) records in the last 13 weeks. Colored squares show days with records.")
            Text("\(total) records in 13 weeks").font(MosaicFont.text(11,relativeTo:.caption2)).foregroundStyle(MosaicTheme.ink)
        }
    }
    private func activityColor(_ notes:[MosaicNote])->Color {
        guard !notes.isEmpty else {return Color(white:242/255)}
        let counts=Dictionary(notes.flatMap(\.tags).map {($0,1)},uniquingKeysWith:+)
        let tag=counts.keys.sorted {counts[$0] == counts[$1] ? $0<$1 : counts[$0,default:0]>counts[$1,default:0]}.first
        return tag.map(MosaicTheme.tagColor) ?? MosaicTheme.dark
    }
}

struct RecentRecordsView: View {
    @EnvironmentObject private var store: MosaicStore
    let capture: (MosaicNote,CaptureEntry) -> Void
    private var notes:[MosaicNote] {
        let start=Calendar.current.date(byAdding:.day,value:-6,to:Calendar.current.startOfDay(for:.now))!
        return store.archive.notes.filter {$0.createdAt >= start && $0.createdAt <= .now}.sorted {$0.createdAt > $1.createdAt}
    }
    var body: some View {
        List {
            if notes.isEmpty { ContentUnavailableView("No records this week",systemImage:"note.text",description:Text("New records will appear here.")) }
            ForEach(notes) { note in
                NavigationLink { MosaicNoteDetailView(noteID:note.id,capture:capture) } label: {
                    VStack(alignment:.leading,spacing:8) {
                        Text(note.title).font(MosaicFont.page).lineLimit(2)
                        Text(note.createdAt,format:.dateTime.month().day()).font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)
                    }.padding(.vertical,6)
                }
            }
        }.wireframePage("Last 7 days")
    }
}
