import SwiftUI

struct TagSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var chosen: [String]
    @State private var detent: PresentationDetent = .height(410)
    @State private var showCreate = false
    @State private var finishAfterCreate = false
    @State private var committed = false
    @FocusState private var editingQuery: Bool
    let recent: [String]
    let available: [String]
    let isImage: Bool
    let onDone: ([String]) -> Void

    init(selected: [String], recent: [String], available: [String] = [], isImage: Bool = false, onDone: @escaping ([String]) -> Void) {
        _chosen = State(initialValue: MosaicNote.normalizedTags(selected))
        self.recent = recent
        self.available = available
        self.isImage = isImage
        self.onDone = onDone
    }

    private var cleaned: String { String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24)) }
    private var allTags: [String] { MosaicNote.normalizedTags(recent + available + chosen) }
    private var exactMatch: String? { allTags.first { $0.caseInsensitiveCompare(cleaned) == .orderedSame } }
    private var results: [String] {
        allTags.filter { !isChosen($0) && (cleaned.isEmpty || $0.localizedCaseInsensitiveContains(cleaned)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Select tags").font(MosaicFont.panel)
                Spacer()
                Button { editingQuery = false; dismiss() } label: {
                    Image("HiFiEditorTagClose").frame(width: 44, height: 44)
                }.buttonStyle(.plain).accessibilityLabel("Cancel tag changes")
            }
            Text(isImage ? "Choose tags for this image." : "Choose tags for this record.").font(MosaicFont.label).foregroundStyle(MosaicTheme.muted)
                .padding(.top, -8)
            HStack(spacing: 10) {
                Image("HiFiEditorTagSearch")
                TextField("Search tags", text: $query)
                    .font(MosaicFont.label).focused($editingQuery).submitLabel(.done)
                    .onSubmit { resolveQuery(finishing: false) }
                    .accessibilityIdentifier("tagSearch")
                if !query.isEmpty {
                    Button { query = "" } label: { Image("HiFiEditorTagClose").frame(width: 44, height: 44) }
                        .buttonStyle(.plain).accessibilityLabel("Clear tag search")
                }
            }.padding(.leading, 14).frame(minHeight: 44).background(MosaicTheme.subtle, in: Capsule())
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !cleaned.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Selected").font(MosaicFont.page)
                            if chosen.isEmpty {
                                Text("No tags selected").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted).frame(minHeight: 34)
                            } else {
                                TagFlow(spacing: 8) { ForEach(chosen, id: \.self) { tagButton($0, selected: true) } }
                            }
                        }.accessibilityIdentifier("selectedTags")
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(cleaned.isEmpty ? "Available tags" : "Search results").font(MosaicFont.page)
                        TagFlow(spacing: 8) { ForEach(cleaned.isEmpty ? allTags : results, id: \.self) { tagButton($0, selected: isChosen($0)) } }
                        if allTags.isEmpty && cleaned.isEmpty {
                            Text("Type a name to create your first tag.")
                                .font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted).padding(.vertical, 8)
                        }
                        if !cleaned.isEmpty && exactMatch == nil {
                            Button { resolveQuery(finishing: false) } label: {
                                HStack(spacing: 8) { Image("HiFiEditorTagPlus"); Text("Create \(cleaned)").font(MosaicFont.label) }.frame(minHeight: 44)
                            }.buttonStyle(.plain).accessibilityIdentifier("createTag")
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.scrollDismissesKeyboard(.interactively).scrollBounceBehavior(.basedOnSize)
                .accessibilityIdentifier("tagOptionsScroll")
            Button("Done") { resolveQuery(finishing: true) }
                .buttonStyle(MosaicButtonStyle(primary: true)).frame(minHeight: 48).disabled(committed)
                .accessibilityIdentifier("confirmTags")
        }
        .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 12)
        .background(MosaicTheme.canvas).foregroundStyle(MosaicTheme.ink)
        .presentationDetents([.height(410), .large], selection: $detent)
        .presentationDragIndicator(.visible).presentationCornerRadius(24)
        .onChange(of: editingQuery) { _, focused in if focused { detent = .large } }
        .alert("New tag", isPresented: $showCreate) {
            TextField("Tag name", text: $query)
            Button("Create tag") {
                chosen = MosaicNote.normalizedTags(chosen + [exactMatch ?? cleaned])
                query = ""
                if finishAfterCreate { commit() }
            }.disabled(cleaned.isEmpty).accessibilityIdentifier("confirmCreateTag")
            Button("Cancel", role: .cancel) { finishAfterCreate = false }
        } message: { Text("Create this tag and select it for the record.") }
    }

    private func tagButton(_ tag: String, selected: Bool) -> some View {
        let palette = MosaicTheme.tagPalette(tag)
        return Button { toggle(tag) } label: {
            HStack(spacing: 6) {
                if selected { Image("HiFiEditorTagCheck") }
                Text(tag).font(MosaicFont.label).lineLimit(1).truncationMode(.tail)
            }.padding(.horizontal, 12).frame(minHeight: 34)
                .background {
                    Capsule().fill(LinearGradient(colors: selected ? palette.selected : [palette.fill, palette.fill], startPoint: .top, endPoint: .bottom))
                }
                .overlay(Capsule().stroke(palette.border, lineWidth: 1))
                .padding(.vertical, 5).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(tag)
            .accessibilityIdentifier("tagOption-" + tag)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func toggle(_ tag: String) {
        if isChosen(tag) { chosen.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame } }
        else { chosen.append(tag) }
    }
    private func isChosen(_ tag: String) -> Bool { chosen.contains { $0.caseInsensitiveCompare(tag) == .orderedSame } }

    private func resolveQuery(finishing: Bool) {
        guard !committed else { return }
        if cleaned.isEmpty { if finishing { commit() }; return }
        if let exactMatch {
            chosen = MosaicNote.normalizedTags(chosen + [exactMatch]); query = ""
            if finishing { commit() }
        } else {
            editingQuery = false; finishAfterCreate = finishing; showCreate = true
        }
    }
    private func commit() {
        guard !committed else { return }
        committed = true; editingQuery = false
        onDone(MosaicNote.normalizedTags(chosen)); dismiss()
    }
}
