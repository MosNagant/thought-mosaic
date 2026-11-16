import SwiftUI


struct RecordHomeView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var entryLab = false
    @State private var pendingCapture: CaptureSession?
    let capture: (MosaicNote, CaptureEntry) -> Void
    private func count(_ category: MosaicCategory) -> Int { store.archive.notes.filter { $0.resolvedCategory == category }.count }
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(spacing: 6) {
                        Text(String(Calendar.current.component(.day,from:context.date))).font(MosaicFont.text(72,"Bold",relativeTo: .largeTitle)).frame(height:72).lineSpacing(0)
                        Text(context.date.formatted(.dateTime.month(.wide).locale(Locale(identifier: "en_US"))) + "  |  " + context.date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "en_US"))))
                            .font(MosaicFont.body)
                    }.padding(.top, 18).padding(.bottom, 23)
                }
                Rectangle().fill(MosaicTheme.line).frame(height: 1)
                VStack(alignment: .leading, spacing: 16) {
                    Text("A falling leaf holds the turning world and its quiet thoughts.")
                        .font(MosaicFont.body).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("— Jun 12, 2020").font(MosaicFont.body).foregroundStyle(MosaicTheme.ink)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }.padding(.top, 23).padding(.bottom, 7)
                GeometryReader { geometry in
                    let scale = geometry.size.width / 362
                    ZStack(alignment: .topLeading) {
                        bubble(.daily, x: 20, y: 369, width: 128, height: 121, scale: scale)
                        Button { capture(MosaicNote(), .direct) } label: {
                            VStack(spacing: 9) { Image("EditorKeyboardIconPlus"); Text("Add record").font(MosaicFont.label) }
                                .frame(width: 104 * scale, height: 110 * scale)
                                .background { Image("HomeCategoryAddRecord").resizable().scaledToFit() }
                        }.buttonStyle(.plain).position(x: 180 * scale, y: 55 * scale).accessibilityIdentifier("newNote").contextMenu {Button("Quick capture demo") {entryLab=true}.accessibilityIdentifier("entryLab");Button("Try the Figma example") {capture(MosaicNote(text:"Their gestures feel so natural. I want to use them in my next figure drawing.",tags:["Street observation","Drawing reference"],attachments:[.init(kind:.sample,filename:"")]),.sample)}.accessibilityIdentifier("sampleFlow")}
                        bubble(.ideas, x: 270, y: 356, width: 112, height: 104, scale: scale)
                        bubble(.travel, x: 76, y: 477, width: 149, height: 111, scale: scale)
                        bubble(.reading, x: 232, y: 479, width: 138, height: 111, scale: scale)
                        bubble(.feelings, x: 20, y: 590, width: 166, height: 112, scale: scale)
                        bubble(.plans, x: 194, y: 616, width: 188, height: 94, scale: scale)
                    }
                }.aspectRatio(362 / 380, contentMode: .fit)
                if let draft = store.archive.draft {
                    Button("Resume draft") { capture(draft, .direct) }.font(MosaicFont.meta)
                        .padding(.top, 12).accessibilityIdentifier("homeResumeDraft")
                }
            }.padding(.horizontal, 20).padding(.bottom, 24).frame(maxWidth: 402).frame(maxWidth: .infinity)
        }.background(MosaicTheme.canvas).toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented:$entryLab,onDismiss:{if let pendingCapture {self.pendingCapture=nil;capture(pendingCapture.note,pendingCapture.entry)}}) {EntryLabView {note,entry in pendingCapture=CaptureSession(note:note,entry:entry);entryLab=false}}
    }
    private func bubble(_ category: MosaicCategory, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, scale: CGFloat) -> some View {
        NavigationLink { CategoryRecordsView(category: category, capture: capture) } label: {
            VStack(spacing: 4) {
                Text(category.title).font(MosaicFont.label).lineLimit(1).minimumScaleFactor(0.7)
                Text("\(count(category)) records").font(MosaicFont.meta)
            }.frame(width: width * scale, height: height * scale)
                .background { Image(category.asset).resizable().scaledToFit() }
                .contentShape(Rectangle())
        }.buttonStyle(.plain).position(x: (x - 20 + width / 2) * scale, y: (y - 330 + height / 2) * scale)
            .accessibilityIdentifier("category-\(category.rawValue)")
    }
}

struct CategoryRecordsView: View {
    @EnvironmentObject private var store: MosaicStore
    let category: MosaicCategory
    let capture: (MosaicNote, CaptureEntry) -> Void
    private var notes: [MosaicNote] { store.archive.notes.filter { $0.resolvedCategory == category } }
    var body: some View {
        List {
            Button { capture(MosaicNote(category:category),.direct) } label: {Label("Add record",systemImage:"plus")}.accessibilityIdentifier("categoryNewNote")
            if notes.isEmpty {
                ContentUnavailableView("No \(category.title) yet", systemImage: "square.and.pencil",
                                       description: Text("Tap the plus button to add a record."))
            }
            ForEach(notes) { note in
                Button { capture(note, .direct) } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(note.title).lineLimit(3).foregroundStyle(MosaicTheme.ink)
                        Text(note.createdAt, format: .dateTime.month().day()).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }.wireframePage(category.title)
    }
}
