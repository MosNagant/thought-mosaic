import SwiftUI


struct RecordHomeView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var entryLab = false
    @State private var choosingHomeTags = false
    @State private var pendingCapture: CaptureSession?
    let capture: (MosaicNote, CaptureEntry) -> Void
    let showOverview: () -> Void
    private let slots: [(asset: String, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat)] = [
        ("HomeCategoryDailyNotes",20,369,128,121), ("HomeCategoryIdeas",270,356,112,104),
        ("HomeCategoryTravel",76,477,149,111), ("HomeCategoryReading",232,479,138,111),
        ("HomeCategoryFeelings",20,590,166,112), ("HomeCategoryPlans",194,616,188,94)
    ]
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(spacing: 6) {
                        Text(String(Calendar.current.component(.day,from:context.date))).font(MosaicFont.text(72,"Bold",relativeTo: .largeTitle)).frame(height:72).lineSpacing(0)
                        Text(context.date.formatted(.dateTime.month(.wide).locale(Locale(identifier: "en_US"))) + "  |  " + context.date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "en_US"))))
                            .font(MosaicFont.body)
                    }.padding(.top, 18).padding(.bottom, 23)
                }.frame(maxWidth: .infinity)
                    .overlay(alignment: .topTrailing) {
                        Button(action: showOverview) {
                            VStack(spacing: 3) {
                                Image("ProfileIconChart").accessibilityHidden(true)
                                Text("Overview").font(MosaicFont.text(11, relativeTo: .caption2))
                            }.frame(width: 64, height: 56).background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 14))
                        }.buttonStyle(.plain).padding(.top, 8)
                            .accessibilityLabel("Record overview").accessibilityIdentifier("homeOverview")
                    }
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
                if let draft = store.archive.draft {
                    Button("Resume draft") { capture(draft, .direct) }.font(MosaicFont.meta)
                        .padding(.top, 12).accessibilityIdentifier("homeResumeDraft")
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var dragOffset: CGFloat = 0
    private func close() { isPresented = false }
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .trailing) {
                if isPresented {
                    Button(action: close) { Color.black.opacity(0.2).ignoresSafeArea() }
                        .buttonStyle(.plain).accessibilityLabel("Dismiss overview")
                        .accessibilityIdentifier("overviewBackdrop").transition(.opacity)
                    OverviewView(capture: capture, onClose: close, browse: { tab in close(); browse(tab) })
                        .frame(width: min(geometry.size.width - 32, 402), height: geometry.size.height)
                        .background(MosaicTheme.canvas)
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 24, bottomLeadingRadius: 24))
                        .shadow(color: .black.opacity(0.1), radius: 12, x: -4)
                        .offset(x: max(0, dragOffset))
                        .simultaneousGesture(DragGesture(minimumDistance: 24)
                            .updating($dragOffset) { value, state, _ in
                                if value.translation.width > abs(value.translation.height) { state = value.translation.width }
                            }
                            .onEnded { value in
                                if value.translation.width > 80 && value.translation.width > abs(value.translation.height) { close() }
                            })
                        .accessibilityElement(children: .contain)
                        .accessibilityAddTraits(.isModal)
                        .accessibilityAction(.escape, close)
                        .accessibilityIdentifier("overviewDrawer")
                        .transition(.move(edge: .trailing))
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: isPresented)
        }.allowsHitTesting(isPresented)
    }
}
