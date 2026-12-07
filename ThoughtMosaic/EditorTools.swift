import SwiftUI
import PencilKit
import Vision
import VisionKit
import UniformTypeIdentifiers

extension MosaicTextStyle {
    var label: String { switch self { case .body: "Body"; case .heading: "Heading"; case .quote: "Quote"; case .code: "Code" } }
    var font: Font { switch self { case .body: MosaicFont.body; case .heading: MosaicFont.title; case .quote: MosaicFont.body.italic(); case .code: .system(.body, design: .monospaced) } }
}

/// A native text view grows for a short note, then scrolls its caret for long notes.
/// Updating only changed text preserves the selection and IME composition while typing.
struct RecordTextEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var focused: Bool
    var style: MosaicTextStyle

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.textColor = UIColor(MosaicTheme.ink)
        view.tintColor = view.textColor
        view.textContainerInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        view.textContainer.lineFragmentPadding = 0
        view.isScrollEnabled = false
        view.adjustsFontForContentSizeCategory = true
        view.accessibilityIdentifier = "thoughtText"
        view.accessibilityLabel = "Record text"
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }
    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        if view.text != text && view.markedTextRange == nil { view.text = text }
        let size: CGFloat = style == .heading ? 24 : 17
        let base = style == .code ? UIFont.monospacedSystemFont(ofSize: size, weight: .regular)
            : UIFont(name: "NotoSansSC-Thin_" + (style == .heading ? "Bold" : "Regular"), size: size) ?? .systemFont(ofSize: size)
        let font = UIFontMetrics(forTextStyle: style == .heading ? .title2 : .body).scaledFont(for: base)
        if view.font != font { view.font = font }
        if focused && !view.isFirstResponder && view.window != nil { view.becomeFirstResponder() }
        else if !focused && view.isFirstResponder { view.resignFirstResponder() }
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0 else { return nil }
        let height = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        uiView.isScrollEnabled = height > 320
        return CGSize(width: width, height: min(320, max(80, height)))
    }
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: RecordTextEditor
        init(_ parent: RecordTextEditor) { self.parent = parent }
        func textViewDidChange(_ textView: UITextView) { parent.text = textView.text }
        func textViewDidBeginEditing(_ textView: UITextView) { parent.focused = true }
        func textViewDidEndEditing(_ textView: UITextView) { parent.focused = false }
    }
}

struct StructuredNoteEditor: View {
    @Binding var note: MosaicNote
    var focused: (Bool) -> Void = { _ in }
    @FocusState private var fieldFocused: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array((note.checklist ?? []).enumerated()), id: \.element.id) { index, item in
                HStack {
                    Button { note.checklist?[index].isDone.toggle() } label: { Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle") }
                        .accessibilityLabel(item.isDone ? "Mark incomplete" : "DoneChecklist").frame(minWidth: 44, minHeight: 44)
                    TextField("Checklist item", text: Binding(get: { note.checklist?[safe: index]?.text ?? "" }, set: { note.checklist?[index].text = $0 }))
                        .focused($fieldFocused).strikethrough(item.isDone).accessibilityIdentifier("checklist-\(index)")
                    Button { note.checklist?.remove(at: index) } label: { Image(systemName: "minus.circle") }.accessibilityLabel("RemoveChecklist")
                }
            }
            if !(note.checklist ?? []).isEmpty { Button("Checklist") { note.checklist?.append(.init()) } }
            if let table = note.table, !table.isEmpty {
                ScrollView(.horizontal) {
                    VStack(spacing: 0) {
                        ForEach(table.indices, id: \.self) { row in
                            HStack(spacing: 0) {
                                ForEach(table[row].indices, id: \.self) { column in
                                    TextField("Content", text: Binding(get: { note.table?[safe: row]?[safe: column] ?? "" }, set: { note.table?[row][column] = $0 }))
                                        .focused($fieldFocused).padding(10).frame(width: 120).border(MosaicTheme.line)
                                        .accessibilityLabel("Row \(row+1), column \(column+1)").accessibilityIdentifier("cell-\(row)-\(column)")
                                }
                                Button { note.table?.remove(at: row) } label: { Image(systemName: "minus.circle") }.frame(width: 44).accessibilityLabel("Delete row \(row+1)")
                            }
                        }
                    }
                }.accessibilityIdentifier("noteTable")
                HStack {
                    Button("Add row") { note.table?.append(Array(repeating: "", count: table[0].count)) }.disabled(table.count >= 30)
                    Button("Add column") { note.table = table.map { $0 + [""] } }.disabled(table[0].count >= 6)
                    Spacer()
                    Button("Delete last column") { note.table = table.map { Array($0.dropLast()) }; if note.table?.first?.isEmpty == true { note.table = nil } }
                }.font(.caption).frame(minHeight: 44)
            }
        }.onChange(of: fieldFocused) { _, value in focused(value) }
    }
}

struct StructuredNoteContent: View {
    let note: MosaicNote
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !note.text.isEmpty { Text(note.text).font((note.textStyle ?? .body).font).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
            ForEach(note.checklist ?? []) { item in Label(item.text, systemImage: item.isDone ? "checkmark.circle.fill" : "circle").strikethrough(item.isDone) }
            if let table = note.table, !table.isEmpty {
                ScrollView(.horizontal) {
                    VStack(spacing: 0) { ForEach(table.indices, id: \.self) { row in HStack(spacing: 0) { ForEach(table[row].indices, id: \.self) { col in Text(table[row][col]).padding(10).frame(width: 120, height: 60, alignment: .leading).lineLimit(3).border(MosaicTheme.line) } } } }
                }
            }
        }
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}

struct InsertTableSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selected = TableSize(rows: 3, columns: 3)
    let insert: (Int, Int) -> Void

    private struct TableSize: Hashable {
        let rows: Int
        let columns: Int
        var label: String { "\(rows) × \(columns)" }
    }
    private let sizes = [TableSize(rows: 2, columns: 2), TableSize(rows: 3, columns: 3), TableSize(rows: 3, columns: 4)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Insert table").font(MosaicFont.panel)
                Spacer()
                Button { dismiss() } label: {
                    Image("HiFiEditorTagClose").frame(width: 44, height: 44)
                }.buttonStyle(.plain).accessibilityLabel("Close table picker")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Choose a table size.").font(MosaicFont.label).foregroundStyle(MosaicTheme.muted)
                    HStack(spacing: 10) {
                        ForEach(sizes, id: \.self) { size in
                            Button { selected = size } label: {
                                Text(size.label).font(MosaicFont.label).frame(maxWidth: .infinity, minHeight: 42)
                                    .background(selected == size ? MosaicTheme.material : MosaicTheme.canvas, in: Capsule())
                                    .overlay(Capsule().stroke(selected == size ? MosaicTheme.secondary : MosaicTheme.line))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityIdentifier("tableSize-\(size.rows)-\(size.columns)")
                                .accessibilityAddTraits(selected == size ? .isSelected : [])
                        }
                    }
                    VStack(spacing: 0) {
                        ForEach(0..<selected.rows, id: \.self) { row in
                            HStack(spacing: 0) {
                                ForEach(0..<selected.columns, id: \.self) { _ in
                                    Rectangle().fill(row == 0 ? MosaicTheme.subtle : MosaicTheme.canvas)
                                        .frame(maxWidth: .infinity).frame(height: 50)
                                        .overlay(Rectangle().stroke(MosaicTheme.line, lineWidth: 1))
                                }
                            }
                        }
                    }.padding(.horizontal, 24).padding(.vertical, 8)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Table preview, \(selected.rows) rows and \(selected.columns) columns")
                }
            }.scrollBounceBehavior(.basedOnSize).accessibilityIdentifier("tablePickerScroll")
            HStack(spacing: 12) {
                Button("Cancel") { dismiss() }.buttonStyle(MosaicButtonStyle())
                Button("Insert table") { insert(selected.rows, selected.columns); dismiss() }
                    .buttonStyle(MosaicButtonStyle(primary: true)).accessibilityIdentifier("confirmInsertTable")
            }
        }
        .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 12)
        .background(MosaicTheme.canvas).foregroundStyle(MosaicTheme.ink)
        .presentationDetents([.height(420), .large]).presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }
}

struct SketchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var canvas = PKCanvasView()
    @State private var hasInk = false
    let save: (UIImage) -> Void
    var body: some View {
        NavigationStack {
            PencilCanvas(canvas: canvas, changed: { hasInk = !canvas.drawing.strokes.isEmpty }).background(.white)
                .navigationTitle("Sketch").navigationBarTitleDisplayMode(.inline)
                .safeAreaInset(edge: .bottom) { HStack {
                    Button("Undo") { canvas.undoManager?.undo(); hasInk = !canvas.drawing.strokes.isEmpty }
                    Spacer(); Text("Draw with a finger or Apple Pencil").font(.caption); Spacer()
                    Button("Clear") { canvas.drawing = PKDrawing(); hasInk = false }
                }.padding().background(.regularMaterial) }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Add to record") {
                        let bounds = canvas.drawing.bounds.insetBy(dx: -20, dy: -20)
                        save(canvas.drawing.image(from: bounds, scale: 2)); dismiss()
                    }.disabled(!hasInk) }
                }
        }
    }
}
private struct PencilCanvas: UIViewRepresentable {
    let canvas: PKCanvasView
    let changed: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(changed) }
    func makeUIView(context: Context) -> PKCanvasView {
        canvas.drawingPolicy = .anyInput; canvas.tool = PKInkingTool(.pen, color: .black, width: 4)
        canvas.backgroundColor = .white; canvas.delegate = context.coordinator
        return canvas
    }
    func updateUIView(_ uiView: PKCanvasView, context: Context) {}
    class Coordinator: NSObject, PKCanvasViewDelegate {
        let changed: () -> Void
        init(_ changed: @escaping () -> Void) { self.changed = changed }
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) { changed() }
    }
}

struct ScanSheet: UIViewControllerRepresentable {
    let finish: ([UIImage]) -> Void
    let failed: (Error?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController { let view = VNDocumentCameraViewController(); view.delegate = context.coordinator; return view }
    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}
    class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: ScanSheet
        init(_ parent: ScanSheet) { self.parent = parent }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) { parent.finish((0..<scan.pageCount).map { scan.imageOfPage(at: $0) }) }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { parent.failed(nil) }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) { parent.failed(error) }
    }
}

func recognizeLocalText(_ image: UIImage) async throws -> String {
    // Render UIImage first to normalize camera orientation before Vision reads pixels.
    let format = UIGraphicsImageRendererFormat(); format.scale = 1
    let normalized = UIGraphicsImageRenderer(size: image.size, format: format).image { _ in image.draw(at: .zero) }
    guard let cg = normalized.cgImage else { throw MosaicError.invalidAttachment }
    return try await Task.detached(priority: .userInitiated) {
        let request = VNRecognizeTextRequest(); request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]; request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: cg).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }.value
}
