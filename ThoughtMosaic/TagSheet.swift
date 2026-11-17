import SwiftUI

struct TagSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var chosen: [String]
    @State private var detent: PresentationDetent = .height(370)
    @FocusState private var editingQuery: Bool
    let recent: [String]
    let available: [String]
    let onDone: ([String]) -> Void

    init(selected: [String], recent: [String], available: [String] = [], onDone: @escaping ([String]) -> Void) {
        _chosen = State(initialValue: selected)
        self.recent = recent
        self.available = available
        self.onDone = onDone
    }

    private var cleaned: String { String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24)) }
    private var tags: [String] {
        MosaicNote.normalizedTags(recent + available + chosen).filter { cleaned.isEmpty || $0.localizedCaseInsensitiveContains(cleaned) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    TextField("Search or create tags", text: $query)
                        .font(.subheadline).padding(12).frame(minHeight: 48)
                        .background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 10))
                        .submitLabel(.done).onSubmit(createTag)
                        .focused($editingQuery)
                        .accessibilityIdentifier("tagSearch")
                    Text(cleaned.isEmpty ? "Your tags" : "Search results").font(.subheadline.bold())
                    TagFlow(spacing: 10) {
                        ForEach(tags, id: \.self) { tag in
                            Button { toggle(tag) } label: { TagChip(text: tag, selected: isChosen(tag)) }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(isChosen(tag) ? .isSelected : [])
                        }
                    }
                    if !cleaned.isEmpty && !tags.contains(where: { $0.lowercased() == cleaned.lowercased() }) {
                        Button("+ Create \(cleaned)", action: createTag)
                            .buttonStyle(MosaicButtonStyle()).accessibilityIdentifier("createTag")
                    }
                }.padding(18)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                Button("Done") { editingQuery = false; onDone(chosen); dismiss() }
                    .buttonStyle(MosaicButtonStyle(primary: true))
                    .accessibilityIdentifier("confirmTags")
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(.regularMaterial)
            }
            .navigationTitle("Tags").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityLabel("Cancel tag changes")
                }
            }
        }
        .presentationDetents([.height(370), .large], selection: $detent)
        .onChange(of: editingQuery) { _, focused in
            if focused { detent = .large }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(26)
    }

    private func toggle(_ tag: String) {
        if isChosen(tag) { chosen.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame } } else { chosen.append(tag) }
    }
    private func isChosen(_ tag: String) -> Bool { chosen.contains { $0.caseInsensitiveCompare(tag) == .orderedSame } }
    private func createTag() {
        guard !cleaned.isEmpty else { return }
        chosen = MosaicNote.normalizedTags(chosen + [cleaned])
        query = ""
    }
}
