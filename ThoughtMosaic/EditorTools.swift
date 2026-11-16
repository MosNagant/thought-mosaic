import SwiftUI
import PencilKit
import Vision
import VisionKit
import UniformTypeIdentifiers

extension MosaicTextStyle {
    var label: String { switch self { case .body: "Body"; case .heading: "Heading"; case .quote: "Quote"; case .code: "Code" } }
    var font: Font { switch self { case .body: .body; case .heading: .title2; case .quote: .body.italic(); case .code: .system(.body, design: .monospaced) } }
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
                }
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
