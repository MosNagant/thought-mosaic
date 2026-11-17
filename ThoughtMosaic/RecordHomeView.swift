import SwiftUI


struct RecordHomeView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var entryLab = false
    @State private var choosingHomeTags = false
    @State private var pendingCapture: CaptureSession?
    let capture: (MosaicNote, CaptureEntry) -> Void
    let showOverview: () -> Void
    private var greeting: String {
        let name = store.archive.profile?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "Hi, Gavin!" : "Hi, \(name)!"
    }
    private let slots: [(asset: String, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat)] = [
        ("HomeCategoryDailyNotes",20,369,128,121), ("HomeCategoryIdeas",270,356,112,104),
        ("HomeCategoryTravel",76,477,149,111), ("HomeCategoryReading",232,479,138,111),
        ("HomeCategoryFeelings",20,590,166,112), ("HomeCategoryPlans",194,616,188,94)
    ]
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Button(action:showOverview) {
                        HStack(spacing: 7) {
                            Image("HomeMenuIcon").accessibilityHidden(true)
                            Group {
                                if let avatar = store.archive.profile?.avatar, let url = store.repository.mediaURL(for: avatar) {
                                    AttachmentImage(url:url,label:"Profile photo").clipShape(Circle())
                                } else { Image("HomeAvatar").resizable().scaledToFit() }
                            }.frame(width:27,height:27).accessibilityHidden(true)
                            Text(greeting).font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted).lineLimit(1)
                        }.padding(.horizontal,10).frame(height:36)
                            .background(MosaicTheme.subtle,in:Capsule())
                            .overlay(Capsule().stroke(MosaicTheme.line,lineWidth:1))
                            .frame(height:44).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Record overview").accessibilityValue(greeting)
                        .accessibilityHint("Opens a summary from the bottom. Pull up for full statistics.").accessibilityIdentifier("homeOverview")
                    Spacer(minLength:8)
                    NavigationLink { DraftsView(capture:capture) } label: {
                        HStack(spacing:4) {
                            Image("DraftIcon").accessibilityHidden(true)
                            Text("Drafts").font(MosaicFont.meta)
                        }.frame(width:80,height:28).background(MosaicTheme.subtle,in:Capsule()).frame(height:44)
                    }.buttonStyle(.plain).fixedSize().accessibilityIdentifier("homeDrafts").accessibilityLabel("Drafts")
                        .accessibilityValue("\(store.archive.allDrafts.count) unfinished records")
                    NavigationLink { DataPrivacyView() } label: {
                        Image("ProfileIconSettings").frame(width:44,height:44)
                    }.buttonStyle(.plain).accessibilityLabel("Settings").accessibilityIdentifier("homeSettings")
                }.padding(.trailing,-6).padding(.top,4).padding(.bottom,-9)
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(spacing: 4) {
                        Text(String(Calendar.current.component(.day,from:context.date))).font(MosaicFont.text(72,"Bold",relativeTo: .largeTitle)).frame(height:72).lineSpacing(0)
                        Text(context.date.formatted(.dateTime.month(.wide).locale(Locale(identifier: "en_US"))) + "  |  " + context.date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "en_US"))))
                            .font(MosaicFont.body).frame(minHeight:28)
                    }.padding(.bottom,17)
                }.frame(maxWidth:.infinity)
                Rectangle().fill(MosaicTheme.line).frame(height: 1)
                VStack(alignment: .leading, spacing: 16) {
                    Text("A falling leaf holds the turning world and its quiet thoughts.")
                        .font(MosaicFont.body).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("— Jun 12, 2020").font(MosaicFont.body).foregroundStyle(MosaicTheme.ink)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }.padding(.top, 23).padding(.bottom, 7)
                HStack {
                    NavigationLink { AllRecordTagsView(capture: capture) } label: { Text("All tags") }
                        .accessibilityIdentifier("allHomeTags")
                    Spacer()
                    Button("Edit home tags") { choosingHomeTags = true }.accessibilityIdentifier("editHomeTags")
                }.font(MosaicFont.meta).frame(minHeight: 44)
                GeometryReader { geometry in
                    let scale = geometry.size.width / 362
                    ZStack(alignment: .topLeading) {
                        ForEach(Array(store.archive.visibleHomeTags.enumerated()), id: \.element) { index, tag in
                            bubble(tag, slot: index, scale: scale)
                        }
                        Button { capture(MosaicNote(), .direct) } label: {
                            VStack(spacing: 9) { Image("EditorKeyboardIconPlus"); Text("Add record").font(MosaicFont.label) }
                                .frame(width: 104 * scale, height: 110 * scale)
                                .background { Image("HomeCategoryAddRecord").resizable().scaledToFit() }
                        }.buttonStyle(.plain).position(x: 180 * scale, y: 55 * scale).accessibilityIdentifier("newNote").contextMenu {Button("Quick capture demo") {entryLab=true}.accessibilityIdentifier("entryLab");Button("Try the Figma example") {capture(MosaicNote(text:"Their gestures feel so natural. I want to use them in my next figure drawing.",tags:["Street observation","Drawing reference"],attachments:[.init(kind:.sample,filename:"")]),.sample)}.accessibilityIdentifier("sampleFlow")}
                    }
                }.aspectRatio(362 / 380, contentMode: .fit)
                if store.archive.visibleHomeTags.isEmpty {
                    Text("Choose your home tags to see their records here.").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)
                }
            }.padding(.horizontal, 20).padding(.bottom, 24).frame(maxWidth: 402).frame(maxWidth: .infinity)
        }.background(MosaicTheme.canvas).toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $choosingHomeTags) { HomeTagsSheet() }
            .sheet(isPresented:$entryLab,onDismiss:{if let pendingCapture {self.pendingCapture=nil;capture(pendingCapture.note,pendingCapture.entry)}}) {EntryLabView {note,entry in pendingCapture=CaptureSession(note:note,entry:entry);entryLab=false}}
    }
    private func bubble(_ tag: String, slot: Int, scale: CGFloat) -> some View {
        let shape = slots[slot]
        let count = store.archive.records(tag: tag).count
        return NavigationLink { TagRecordsView(tag: tag, capture: capture) } label: {
            VStack(spacing: 4) {
                Text(tag).font(MosaicFont.label).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                Text("\(count) records").font(MosaicFont.meta)
            }.padding(.horizontal, 8).frame(width: shape.width * scale, height: shape.height * scale)
                .background { Image(shape.asset).resizable().scaledToFit() }.contentShape(Rectangle())
        }.buttonStyle(.plain)
            .position(x: (shape.x - 20 + shape.width / 2) * scale, y: (shape.y - 330 + shape.height / 2) * scale)
            .accessibilityIdentifier("home-tag-\(tag)")
            .accessibilityLabel("\(tag), \(count) records")
    }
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
                                    HStack(spacing:8) { Text("Continue editing").font(MosaicFont.label); Image("DraftContinue").accessibilityHidden(true) }.foregroundStyle(MosaicTheme.muted)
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
                        Text("Choose Keep draft when leaving an unfinished record. It will appear here.").font(MosaicFont.body).foregroundStyle(MosaicTheme.muted)
                    }.padding(20).frame(maxWidth:.infinity,alignment:.leading).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:18))
                }
            }.padding(.horizontal,20).padding(.top,18).padding(.bottom,24).frame(maxWidth:402).frame(maxWidth:.infinity)
        }.safeAreaInset(edge:.top,spacing:0) {
            HStack {
                Button { dismiss() } label: { Image("DraftBack").frame(width:44,height:44) }.accessibilityLabel("Back")
                Spacer(); Text("Drafts").font(MosaicFont.page); Spacer(); Color.clear.frame(width:44,height:44)
            }.padding(.horizontal,8).padding(.top,8).background(.white)
        }.background(.white).toolbar(.hidden,for:.navigationBar).preference(key:WireframeChromeHiddenKey.self,value:true)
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
    let capture: (MosaicNote, CaptureEntry) -> Void
    let browse: (WorkspaceTab) -> Void
    let compare: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var dragOffset: CGFloat = 0
    private func close() { isPresented = false }
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                if isPresented {
                    Button(action: close) { Color.black.opacity(0.2).ignoresSafeArea() }
                        .buttonStyle(.plain).accessibilityLabel("Dismiss overview")
                        .accessibilityIdentifier("overviewBackdrop").transition(.opacity)
                    OverviewView(capture: capture, onClose: close, browse: { tab in close(); browse(tab) }, compare: compare)
                        .frame(width: min(geometry.size.width - 32, 402), height: geometry.size.height)
                        .background(MosaicTheme.canvas)
                        .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 24, topTrailingRadius: 24))
                        .shadow(color: .black.opacity(0.1), radius: 12, x: 4)
                        .offset(x: min(0, dragOffset))
                        .simultaneousGesture(DragGesture(minimumDistance: 24)
                            .updating($dragOffset) { value, state, _ in
                                if value.translation.width < -abs(value.translation.height) { state = value.translation.width }
                            }
                            .onEnded { value in
                                if value.translation.width < -80 && -value.translation.width > abs(value.translation.height) { close() }
                            })
                        .accessibilityElement(children: .contain)
                        .accessibilityAddTraits(.isModal)
                        .accessibilityAction(.escape, close)
                        .accessibilityIdentifier("overviewDrawer")
                        .transition(.move(edge: .leading))
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: isPresented)
        }.allowsHitTesting(isPresented)
    }
}

struct HomeOverviewSheet: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var detent: PresentationDetent = .height(330)
    let capture: (MosaicNote, CaptureEntry) -> Void
    let browse: (WorkspaceTab) -> Void
    let compare: () -> Void
    private var compact: PresentationDetent { .height(typeSize.isAccessibilitySize ? 460 : 330) }
    private var expanded: Bool { detent == .large }
    private var recentCount: Int {
        let now = Date()
        let start = Calendar.current.date(byAdding:.day,value:-6,to:Calendar.current.startOfDay(for:now))!
        return store.archive.notes.filter { $0.createdAt >= start && $0.createdAt <= now }.count
    }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text("Record overview").font(MosaicFont.page)
                Spacer()
                Button("Close") { dismiss() }.font(MosaicFont.label).frame(minWidth:44,minHeight:44)
                    .accessibilityIdentifier("closeBottomOverview")
            }.padding(.horizontal,20).padding(.top,14)
            HStack {
                Button(expanded ? "Show summary" : "Expand overview") {
                    withAnimation(.easeInOut(duration:0.22)) { detent = expanded ? compact : .large }
                }.accessibilityIdentifier("resizeBottomOverview")
                Spacer()
                Button("Try left drawer",action:compare).accessibilityIdentifier("tryLeftOverview")
            }.font(MosaicFont.meta).frame(minHeight:44).padding(.horizontal,20)
            if expanded {
                OverviewView(capture:capture,browse:browse,showsHeader:false)
                    .accessibilityIdentifier("overviewFullStatistics")
            } else {
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        HStack(spacing:8) {
                            summaryStat("Records",count:store.archive.notes.count)
                            summaryStat("Boards",count:store.archive.visibleBoards.count)
                            summaryStat("Last 7 days",count:recentCount)
                        }
                        if let latest = store.archive.notes.map(\.createdAt).max() {
                            Text("Latest record · " + latest.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier:"en_US"))))
                                .font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)
                        } else { Text("Save your first record to start your activity history.").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted) }
                        Text("Pull up for full statistics").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)
                    }.padding(.horizontal,20).padding(.top,8).padding(.bottom,20)
                }.accessibilityIdentifier("overviewSummary")
            }
        }.background(MosaicTheme.canvas)
            .accessibilityElement(children:.contain)
            .accessibilityIdentifier("overviewBottomSheet")
            .presentationDetents([compact,.large],selection:$detent)
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.resizes)
            .presentationCornerRadius(24)
            .onAppear { detent = compact }
    }
    private func summaryStat(_ title: String, count: Int) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Text(title).font(MosaicFont.meta)
            Text("\(count)").font(MosaicFont.title).monospacedDigit()
        }.frame(maxWidth:.infinity,alignment:.leading).padding(12)
            .background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:16))
            .accessibilityElement(children:.combine)
    }
}
