import SwiftUI

enum WorkspaceTab: Hashable { case record, find, boards, profile }

struct RecordHomeView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dynamicTypeSize) private var typeSize
    let capture: (MosaicNote, CaptureEntry) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(spacing: 2) {
                        Text(context.date, format: .dateTime.day())
                            .font(.system(size: 56, weight: .bold)).monospacedDigit()
                        Text(context.date, format: .dateTime.month(.wide).weekday(.wide))
                            .font(.body).foregroundStyle(MosaicTheme.secondary)
                    }.frame(maxWidth: .infinity).padding(.top, 8)
                }
                Divider()
                VStack(alignment: .leading, spacing: 16) {
                    Text(store.archive.notes.first != nil
                         ? String(store.archive.notes[0].title.prefix(90)) : "一片落叶，也能留住世界转动时的细小念头。")
                        .font(.body).lineSpacing(6).frame(maxWidth: .infinity, alignment: .leading)
                    if let note = store.archive.notes.first {
                        Text(note.createdAt, format: .dateTime.year().month().day())
                            .font(.caption).foregroundStyle(MosaicTheme.muted).frame(maxWidth: .infinity, alignment: .trailing)
                    } else {
                        Text("从今天的第一条记录开始").font(.caption).foregroundStyle(MosaicTheme.muted)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                if typeSize.isAccessibilitySize {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160))], spacing: 12) {
                        newRecord
                        ForEach(MosaicCategory.allCases) { category in categoryLink(category) }
                    }
                } else {
                    VStack(spacing: 0) {
                        HStack(alignment: .top, spacing: 4) {
                            categoryLink(.daily).padding(.top, 32)
                            newRecord
                            categoryLink(.ideas).padding(.top, 22)
                        }
                        HStack(spacing: 8) {
                            categoryLink(.travel)
                            categoryLink(.reading)
                        }.padding(.leading, 44)
                        HStack(spacing: 8) {
                            categoryLink(.feelings)
                            categoryLink(.plans).padding(.top, 16)
                        }
                    }
                }
                if let draft = store.archive.draft {
                    Button { capture(draft, .direct) } label: {
                        Label("继续上次的草稿", systemImage: "doc.text")
                    }.buttonStyle(MosaicButtonStyle()).accessibilityIdentifier("homeResumeDraft")
                }
            }.padding(.horizontal, 20).padding(.bottom, 24)
                .frame(maxWidth: 440).frame(maxWidth: .infinity)
        }
        .background(MosaicTheme.canvas)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var newRecord: some View {
        Button { capture(MosaicNote(), .direct) } label: {
            VStack(spacing: 10) {
                Image("HomeIconPlus")
                Text("新增记录").font(.subheadline.weight(.medium))
            }.frame(maxWidth: .infinity, minHeight: 110)
                .background { Image("HomeCategoryAddRecord").resizable().scaledToFit() }
        }.buttonStyle(.plain).accessibilityIdentifier("newNote")
    }

    private func categoryLink(_ category: MosaicCategory) -> some View {
        NavigationLink {
            CategoryRecordsView(category: category, capture: capture)
        } label: {
            VStack(spacing: 6) {
                Text(category.title).font(.headline).minimumScaleFactor(0.85)
                Text("\(store.archive.notes.filter { $0.resolvedCategory == category }.count) 条记录")
                    .font(.caption)
            }.frame(maxWidth: .infinity, minHeight: category == .plans ? 94 : 112)
                .background { Image(category.asset).resizable().scaledToFit() }
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("category-\(category.rawValue)")
    }
}

struct CategoryRecordsView: View {
    @EnvironmentObject private var store: MosaicStore
    let category: MosaicCategory
    let capture: (MosaicNote, CaptureEntry) -> Void
    private var notes: [MosaicNote] { store.archive.notes.filter { $0.resolvedCategory == category } }
    var body: some View {
        List {
            if notes.isEmpty {
                ContentUnavailableView("还没有\(category.title)", systemImage: "square.and.pencil",
                                       description: Text("点右上角的加号，在这个分类里记一条。"))
            }
            ForEach(notes) { note in
                Button { capture(note, .direct) } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(note.title).lineLimit(3).foregroundStyle(MosaicTheme.ink)
                        Text(note.createdAt, format: .dateTime.month().day()).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }.navigationTitle(category.title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { capture(MosaicNote(category: category), .direct) } label: { Image(systemName: "plus") }
                        .accessibilityLabel("在\(category.title)中新建记录").accessibilityIdentifier("categoryNewNote")
                }
            }
    }
}
