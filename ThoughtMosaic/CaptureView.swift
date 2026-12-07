import SwiftUI
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers
import VisionKit

struct CaptureView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var audio = AudioService()
    @State private var note: MosaicNote
    @State private var original: MosaicNote
    @State private var sheet: Sheet?
    @State private var pendingSheet: Sheet?
    @State private var showPhotos = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var importing = false
    @State private var requestingAudio = false
    @State private var showExit = false
    @State private var showNewTag = false
    @State private var newTagName = ""
    @State private var saved = false
    @State private var finishing = false
    @State private var draftTask: Task<Void, Never>?
    @State private var lastDraftSnapshot: MosaicNote?
    @State private var openedEntry = false
    @State private var importedKind: MosaicAttachment.Kind = .photo
    @State private var resumeEditingAfterExit = false
    @State private var audioStartTask: Task<Void, Never>?
    @State private var showFiles = false
    @State private var extractingText = false
    @State private var recognizedText = ""
    @State private var pendingTool: String?
    @State private var keyboardVisible = false
    @State private var reviewingImage = false
    @State private var pendingImageReview = false
    @State private var reviewTagOptions: [String] = []
    @State private var editingText = false
    @FocusState private var editingTitle: Bool
    @State private var editingStructure = false
    let entry: CaptureEntry

    enum Sheet: String, Identifiable { case tags, camera, add, table, drawing, scan, recognized; var id: String { rawValue } }

    init(note: MosaicNote, entry: CaptureEntry) {
        _note = State(initialValue: note)
        _original = State(initialValue: note)
        self.entry = entry
    }

    private var editorContentWidth: CGFloat { UIDevice.current.userInterfaceIdiom == .pad ? 640 : 440 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ZStack {
                    Text(isSavedNote ? "Edit record" : "New record").font(MosaicFont.page)
                        .padding(.horizontal, 80).lineLimit(1).minimumScaleFactor(0.8)
                    HStack {
                    Button { if reviewingImage { reviewingImage = false } else { requestExit() } } label: { Image("Record2ReviewIconBack").frame(width:44,height:44).background(MosaicTheme.subtle,in:Circle()) }.buttonStyle(.plain).accessibilityIdentifier("exitEditor").accessibilityLabel("Back")
                    Spacer()
                    Button(action: save) {
                        Group {
                            if !reviewingImage { Text("Done").font(MosaicFont.label) }
                            else { Image("Record2ReviewVector1") }
                        }.foregroundStyle(.white).frame(width:76,height:44).background(MosaicTheme.action,in:Capsule())
                    }
                        .disabled(!note.hasContent || audio.isRecording || importing || requestingAudio || finishing).accessibilityIdentifier("saveNote").accessibilityLabel(reviewingImage ? "Confirm and save" : "Done")
                    }
                }.foregroundStyle(MosaicTheme.ink).padding(.horizontal,20).padding(.top,8).padding(.bottom,24)
                    .frame(maxWidth: editorContentWidth).frame(maxWidth: .infinity)
                if reviewingImage { imageReview } else { editor }
            }
            .background(reviewingImage ? Color(white: 0.66) : MosaicTheme.canvas)
            .toolbar(.hidden,for:.navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !reviewingImage && (keyboardVisible || editingText || editingTitle || editingStructure || audio.isRecording) {
                    VStack(spacing:8) {
                        if audio.isRecording { recordingCard }
                        editorToolbar
                    }.padding(.horizontal,12).padding(.bottom,4)
                        .frame(maxWidth: editorContentWidth).frame(maxWidth: .infinity)
                        .background(MosaicTheme.canvas)
                }
            }
            .alert("Unsaved changes", isPresented: $showExit) {
                Button("Keep draft", action: keepAndExit)
                    .accessibilityIdentifier("keepDraft")
                Button(isSavedNote ? "Discard changes" : "Discard record", role: .destructive) {
                    discardAndExit()
                }
                Button("Keep editing", role: .cancel) { editingText = resumeEditingAfterExit }
            } message: { Text("What would you like to do with this record?") }
        }
        .interactiveDismissDisabled()
        .sheet(item: $sheet, onDismiss: { if let tool = pendingTool { pendingTool = nil; performTool(tool) } }) { value in
            switch value {
            case .tags:
                TagSheet(selected: note.tags, recent: store.archive.recentTags, available: store.archive.allTags, isImage: hasImageAttachment) { note.tags = $0 }
            case .add: addPanel
            case .table: InsertTableSheet { rows, columns in
                note.table = Array(repeating: Array(repeating: "", count: columns), count: rows)
            }
            case .drawing: SketchSheet { addImage($0, kind: .drawing) }
            case .scan: ScanSheet(finish: { images in images.forEach { addImage($0, kind: .photo) }; sheet = nil }, failed: { error in sheet = nil; if let error { store.message = error.localizedDescription } })
            case .recognized:
                NavigationStack {
                    TextEditor(text: $recognizedText).padding().navigationTitle("Review extracted text")
                        .safeAreaInset(edge: .bottom) { Text("Processed on your device. Review the text before inserting it. Images are not uploaded.").font(.caption).padding() }
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { sheet = nil } }
                            ToolbarItem(placement: .confirmationAction) { Button("Insert text") { note.text += (note.text.isEmpty ? "" : "\n") + recognizedText; sheet = nil }.disabled(recognizedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
                        }
                }
            case .camera:
                CameraPicker(onImage: { image in
                    addImage(image, kind: .photo)
                    sheet = nil
                }, onCancel: { sheet = nil }).ignoresSafeArea()
            }
        }
        .photosPicker(isPresented: $showPhotos, selection: $selectedPhoto, matching: .images)
        .onChange(of: selectedPhoto) { _, value in
            guard let value else { return }
            importing = true
            Task { @MainActor in
                defer { importing = false; selectedPhoto = nil }
                do {
                    guard let data = try await value.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                        throw MosaicError.invalidAttachment
                    }
                    if extractingText {
                        recognizedText = try await recognizeLocalText(image)
                        if recognizedText.isEmpty { store.message = "No text found. Try a clear, upright image." }
                        else { sheet = .recognized }
                    } else { addImage(image, kind: importedKind) }
                } catch { store.message = "Could not import the image.\n\(error.localizedDescription)" }
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.pdf, .plainText]) { result in
            do {
                let url = try result.get(); let scoped = url.startAccessingSecurityScopedResource(); defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                var attachment = try store.repository.importMedia(Data(contentsOf: url), kind: .file, extension: url.pathExtension.lowercased())
                attachment.displayName = url.lastPathComponent; note.attachments.append(attachment)
            } catch { store.message = "Could not import the file. Choose a PDF or TXT file under 25 MB.\n\(error.localizedDescription)" }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardVisible = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
            keyboardVisible = false
            let next = pendingSheet
            pendingSheet = nil
            if pendingImageReview && !finishing {
                pendingImageReview = false
                beginImageReview()
            } else if let next, !finishing { sheet = next }
        }
        .alert("Notice", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
            Button("OK") { store.message = nil }
        } message: { Text(store.message ?? "") }
        .task {
            guard !openedEntry else { return }
            openedEntry = true
            let initialEntry = store.requestedEntry ?? entry
            store.requestedEntry = nil
            await handleEntry(initialEntry)
        }
        .onChange(of: store.requestedEntry) { _, value in
            // The parent resumes a queued shortcut after this editor has dismissed.
            guard let value, !finishing else { return }
            if note.hasContent && !saved {
                store.message = "The shortcut is ready. Save or exit this record before starting another."
            } else {
                store.requestedEntry = nil
                Task { await handleEntry(value) }
            }
        }
        .onChange(of: scenePhase) { _, value in
            if value != .active && !saved && !finishing {
                if value == .background { pendingSheet = nil; finishRecording() }
                persistDraft()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in
            if audio.isRecording { finishRecording() }
        }
        .onChange(of: note) { _, _ in
            if reviewingImage { reviewTagOptions = MosaicNote.normalizedTags(reviewTagOptions + note.tags) }
            scheduleDraft()
        }
        .onDisappear {
            pendingSheet = nil
            draftTask?.cancel(); audioStartTask?.cancel()
            finishRecording(); audio.stopPlayback()
            if !saved && !finishing { persistDraft() }
        }
    }

    private var hasImageAttachment: Bool {
        note.attachments.contains { attachment in
            switch attachment.kind { case .photo, .screenshot, .drawing, .sample: true; case .audio, .file: false }
        }
    }
    private var isTyping: Bool { keyboardVisible || editingText || editingTitle || editingStructure }
    /// Every record passes through tag selection before it becomes a saved record.
    /// Its top bar remains outside the scrolling content so confirmation is always reachable.
    private var imageReview: some View {
        GeometryReader { viewport in
            VStack(spacing: 20) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(note.title).font(MosaicFont.title)
                            StructuredNoteContent(note: note)
                        }.padding(.horizontal, 16).padding(.top, 20)
                        ForEach(note.attachments) { attachment in
                            Group {
                                if attachment.kind == .sample { SampleMaterialView() }
                                else if [.audio, .file].contains(attachment.kind) { Text(attachment.label).font(MosaicFont.label).padding(12) }
                                else if let url = store.repository.mediaURL(for: attachment) { AttachmentImage(url: url, label: attachment.label) }
                            }.clipShape(RoundedRectangle(cornerRadius: 16)).padding(.horizontal, 8)
                        }
                    }.padding(.bottom, 8).frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(MosaicTheme.ink).background(Color(white: 0.98), in: RoundedRectangle(cornerRadius: 24))
                        .overlay(RoundedRectangle(cornerRadius: 24).stroke(MosaicTheme.line))
                        .padding(.horizontal, 20)
                }.scrollBounceBehavior(.basedOnSize)
                VStack(spacing: 14) {
                    Capsule().fill(Color(white: 0.8)).frame(width: 36, height: 5).padding(.top, 12).accessibilityHidden(true)
                    ScrollView { tagSummary.padding(.horizontal, 20).padding(.bottom, 16) }
                        .scrollBounceBehavior(.basedOnSize)
                }.frame(height: max(228, min(320, viewport.size.height * 0.44)))
                    .frame(maxWidth: .infinity).background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
            }.frame(maxWidth: editorContentWidth).frame(maxWidth: .infinity)
        }.accessibilityIdentifier("imageTagReview")
            .background(alignment: .bottom) { Color.white.frame(height: 34).ignoresSafeArea(edges: .bottom) }
    }
    private var editor: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                recordFields
                    .background(hasImageAttachment ? Color(white: 0.98) : .clear, in: RoundedRectangle(cornerRadius: 24))
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(hasImageAttachment ? MosaicTheme.line : .clear, lineWidth: 1))
                if !isTyping {
                    tagSummary
                }
            }
            .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 24)
            .frame(maxWidth: editorContentWidth).frame(maxWidth: .infinity)
        }.scrollDismissesKeyboard(.interactively).accessibilityIdentifier("captureScroll")
    }
    private var recordFields: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 16) {
            TextField("To my future self", text: Binding(get: { note.titleText ?? "" }, set: { note.titleText = $0 }))
                .font(MosaicFont.title).focused($editingTitle).accessibilityIdentifier("noteTitle")
            if !hasImageAttachment { Divider().overlay(MosaicTheme.line) }
            ZStack(alignment: .topLeading) {
                if note.text.isEmpty {
                    Text("Write what is on your mind...").foregroundStyle(MosaicTheme.muted)
                        .padding(.top, 8).allowsHitTesting(false)
                }
                RecordTextEditor(text: $note.text, focused: $editingText, style: note.textStyle ?? .body)
                    .frame(minHeight: 80)
            }.font(MosaicFont.body)
            if !(note.checklist ?? []).isEmpty || !(note.table ?? []).isEmpty {
                StructuredNoteEditor(note: $note, focused: { editingStructure = $0 })
            }
            }.padding(hasImageAttachment ? 20 : 0)
            ForEach(note.attachments) { attachment in
                attachmentCard(attachment).padding(.horizontal, hasImageAttachment ? 8 : 0)
            }
            if importing { ProgressView("Processing attachment…") }
        }.padding(.bottom, hasImageAttachment ? 8 : 0).foregroundStyle(MosaicTheme.ink)
    }
    private var tagSummary: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { presentSheet(.tags) } label: {
                HStack(spacing: 14) {
                    Image("Record2ReviewIconTag")
                    Text("Tags").font(MosaicFont.body)
                    Spacer()
                    Image("Record2ReviewIconNext")
                }.frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("addTags")
            if reviewingImage {
                TagFlow(spacing: 8) {
                    ForEach(MosaicNote.normalizedTags(reviewTagOptions + note.tags), id: \.self) { tag in
                        let selected = note.tags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame }
                        let palette = MosaicTheme.tagPalette(tag)
                        Button {
                            if selected { note.tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame } }
                            else { note.tags = MosaicNote.normalizedTags(note.tags + [tag]) }
                        } label: {
                            Text(tag).font(MosaicFont.label).padding(.horizontal, 12).frame(minHeight: 44)
                                .background(selected ? palette.fill : MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 18))
                                .overlay(RoundedRectangle(cornerRadius: 18).stroke(selected ? palette.border : MosaicTheme.line))
                        }.buttonStyle(.plain).accessibilityIdentifier("review-tag-" + tag)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            } else if !note.tags.isEmpty {
                TagFlow(spacing: 8) {
                    ForEach(note.tags, id: \.self) { tag in
                        Button { presentSheet(.tags) } label: { TagChip(text: tag) }
                            .buttonStyle(.plain)
                    }
                }
            }
            if reviewingImage || hasImageAttachment {
                Button { newTagName = ""; showNewTag = true } label: {
                    Text("+ New tag").font(MosaicFont.label).padding(.horizontal, 16).frame(minHeight: 44)
                        .background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(MosaicTheme.line))
                }.buttonStyle(.plain).accessibilityIdentifier("quickCreateTag")
            }
        }.foregroundStyle(MosaicTheme.ink)
        .alert("New tag", isPresented: $showNewTag) {
            TextField("Tag name", text: $newTagName)
            Button("Create tag") {
                let name = String(newTagName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
                let existing = store.archive.allTags.first { $0.caseInsensitiveCompare(name) == .orderedSame }
                note.tags = MosaicNote.normalizedTags(note.tags + [existing ?? name])
            }.disabled(newTagName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) { }
        }
    }
    @ViewBuilder private func attachmentCard(_ attachment: MosaicAttachment) -> some View {
        switch attachment.kind {
        case .photo, .screenshot, .drawing, .sample:
            ZStack(alignment: .topTrailing) {
                if attachment.kind == .sample {
                    SampleMaterialView()
                } else if let url = store.repository.mediaURL(for: attachment) {
                    AttachmentImage(url: url, label: attachment.label)
                } else {
                    Text("Attachment unavailable").font(MosaicFont.meta).padding()
                        .frame(maxWidth: .infinity, minHeight: 130)
                }
                Button { note.attachments.removeAll { $0.id == attachment.id } } label: {
                    Image("HiFiEditorTagClose").frame(width: 32, height: 32)
                        .background(.white.opacity(0.92), in: Circle()).frame(width: 44, height: 44)
                }.buttonStyle(.plain).accessibilityLabel("Remove " + attachment.label)
            }.clipShape(RoundedRectangle(cornerRadius: 16))
        case .audio, .file:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    TagChip(text: attachment.label, selected: true)
                    Spacer()
                    Button {
                        if audio.playingID == attachment.id { audio.stopPlayback() }
                        note.attachments.removeAll { $0.id == attachment.id }
                    } label: { Image("HiFiEditorTagClose").frame(width: 44, height: 44) }
                        .buttonStyle(.plain).accessibilityLabel("Remove " + attachment.label)
                }
                if attachment.kind == .audio {
                    Button {
                        guard let url = store.repository.mediaURL(for: attachment) else { return }
                        do { try audio.play(attachment, at: url) } catch { store.message = error.localizedDescription }
                    } label: {
                        HStack {
                            Text(audio.playingID == attachment.id ? "Stop playing" : "Play audio")
                            Spacer()
                            Text(recordingTime(attachment.duration ?? 0)).monospacedDigit()
                        }.padding(12)
                    }.buttonStyle(.plain).disabled(audio.isRecording)
                } else if let url = store.repository.mediaURL(for: attachment) {
                    ShareLink(item: url) { Label(attachment.label, systemImage: "doc") }.padding()
                }
            }.padding(10).background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(MosaicTheme.line))
        }
    }

    private var recordingCard: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Recording").font(.headline)
                Text(recordingTime(audio.elapsed)).font(.title2.bold()).monospacedDigit()
            }
            Spacer()
            Button("Stop recording", action: finishRecording).buttonStyle(MosaicButtonStyle(primary: true))
                .frame(maxWidth: 150).accessibilityIdentifier("stopRecording")
        }.padding(16).background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(MosaicTheme.line))
    }

    private func hideKeyboard() {
        editingText = false; editingTitle = false; editingStructure = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
    private func presentSheet(_ value: Sheet) {
        guard !finishing else { return }
        let waitsForKeyboard = keyboardVisible
        // Register before resigning so a synchronous keyboard notification cannot be missed.
        pendingSheet = waitsForKeyboard ? value : nil
        hideKeyboard()
        if !waitsForKeyboard { sheet = value }
    }
    private var editorToolbar: some View {
        HStack {
            Menu {
                Picker("Format", selection: Binding(get: { note.textStyle ?? .body }, set: { note.textStyle = $0 })) {
                    ForEach(MosaicTextStyle.allCases, id: \.self) { Text($0.label).tag($0) }
                }
            } label: { Text("Format").font(MosaicFont.label).frame(minHeight: 44) }.accessibilityLabel("Format")
            Spacer()
            Button { note.checklist = (note.checklist ?? []) + [.init()] } label: { Image("HiFiEditorChecklist").frame(width: 44, height: 44) }.accessibilityLabel("Checklist").accessibilityIdentifier("addChecklist")
            Spacer()
            Button { showTablePicker() } label: { Image("HiFiEditorTable").frame(width: 44, height: 44) }.accessibilityLabel("Table").accessibilityIdentifier("addTable")
            Spacer()
            Button {
                hideKeyboard(); requestingAudio=true
                audioStartTask=Task { @MainActor in defer { requestingAudio=false }; do { try await audio.start() } catch is CancellationError {} catch { store.message=error.localizedDescription } }
            } label: { Image("HiFiEditorMic").frame(width: 44, height: 44) }.accessibilityLabel("Record audio").accessibilityIdentifier("recordAudio")
            Spacer(minLength: 0)
            Button { presentSheet(.add) } label: { Image("HiFiEditorPlus").frame(width: 44, height: 44) }.accessibilityLabel("Add").accessibilityIdentifier("moreMaterials")
            Spacer(minLength: 0)
            Button { hideKeyboard() } label: { Image(systemName: "keyboard.chevron.compact.down").font(.system(size: 17)).frame(width: 44, height: 44) }
                .accessibilityLabel("Dismiss keyboard").accessibilityIdentifier("dismissKeyboard")
        }.padding(.horizontal,8).frame(height:48).background(Color(white: 0.975),in:Capsule())
            .overlay(Capsule().stroke(MosaicTheme.line, lineWidth: 1))
            .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
            .disabled(importing || audio.isRecording || requestingAudio)
    }
    private var addPanel: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("Add").font(MosaicFont.panel)
                Spacer()
                Button { sheet = nil } label: {
                    Image("HiFiEditorAddClose").frame(width: 38, height: 38)
                        .background(MosaicTheme.subtle, in: Circle()).frame(width: 44, height: 44)
                }.buttonStyle(.plain).accessibilityLabel("Close add panel")
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 24) {
                    ForEach([("image", "Photos", "Image"), ("camera", "Camera", "Camera"), ("drawing", "Sketch", "Pen"), ("table", "Table", "Table"), ("file", "Files", "Folder"), ("scan", "Scan", "Scan"), ("ocr", "Extract text", "Text")], id: \.0) { tool in
                        Button { pendingTool = tool.0; sheet = nil } label: {
                            VStack(spacing: 8) {
                                Image("HiFiEditorAdd" + tool.2)
                                    .frame(maxWidth: .infinity).frame(height: 74)
                                    .background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 18))
                                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(MosaicTheme.line.opacity(0.55), lineWidth: 0.75))
                                Text(tool.1).font(MosaicFont.label).lineLimit(2).minimumScaleFactor(0.8)
                            }.frame(maxWidth: .infinity).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("material-" + tool.0)
                    }
                }
            }.scrollBounceBehavior(.basedOnSize).accessibilityIdentifier("addMaterialsScroll")
        }
        .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 20)
        .foregroundStyle(MosaicTheme.ink).background(MosaicTheme.canvas)
        .presentationDetents([.height(456), .large]).presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }
    private func showTablePicker() {
        if note.table == nil || note.table?.isEmpty == true { presentSheet(.table) }
        else { hideKeyboard(); store.message = "This record already has a table. Add rows or columns below the table." }
    }
    private func performTool(_ tool: String) {
        switch tool {
        case "image", "ocr": extractingText = tool == "ocr"; importedKind = .photo; showPhotos = true
        case "camera": Task { await openCamera() }
        case "drawing": sheet = .drawing
        case "table": showTablePicker()
        case "file": showFiles = true
        case "scan":
            if VNDocumentCameraViewController.isSupported { sheet = .scan }
            else { store.message = "Document scanning is unavailable. Import a document photo and use Extract text instead." }
        default: break
        }
    }

    private var isSavedNote: Bool { store.archive.notes.contains { $0.id == note.id } }

    private func requestExit() {
        pendingImageReview = false
        guard !finishing else { return }
        guard !importing else { store.message = "The attachment is still importing. Please wait a moment."; return }
        pendingSheet = nil
        resumeEditingAfterExit = editingText
        hideKeyboard()
        audioStartTask?.cancel()
        finishRecording()
        audio.stopPlayback()
        let savedRecord = store.archive.notes.first { $0.id == note.id }
        if note != original || (note.hasContent && savedRecord != note) { showExit = true }
        else { finishing = true; draftTask?.cancel(); dismiss() }
    }
    private func beginImageReview() {
        reviewTagOptions = MosaicNote.normalizedTags(note.tags + store.archive.recentTags + store.archive.allTags)
        reviewingImage = true
    }
    private func save() {
        guard !finishing, note.hasContent, !audio.isRecording, !importing, !requestingAudio else { return }
        pendingSheet = nil
        if !reviewingImage {
            pendingImageReview = keyboardVisible
            hideKeyboard(); audio.stopPlayback()
            if !pendingImageReview { beginImageReview() }
            return
        }
        pendingImageReview = false
        finishing = true; draftTask?.cancel()
        hideKeyboard(); audio.stopPlayback()
        if store.save(note) {
            original = note; saved = true; store.savedSuccessfully = true; dismiss()
        } else { finishing = false; scheduleDraft() }
    }
    private func keepAndExit() {
        guard !finishing else { return }
        pendingSheet = nil
        finishing = true; draftTask?.cancel()
        if store.keepDraft(note) { dismiss() } else { finishing = false }
    }
    private func discardAndExit() {
        guard !finishing else { return }
        pendingSheet = nil
        finishing = true; draftTask?.cancel()
        if store.discardDraft(id: note.id) { dismiss() } else { finishing = false }
    }
    private func scheduleDraft() {
        draftTask?.cancel()
        guard !saved && !finishing else { return }
        draftTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(650)) } catch { return }
            guard !Task.isCancelled else { return }
            persistDraft()
        }
    }
    /// Save recovery content without publishing an unfinished edit as a record.
    private func persistDraft() {
        guard !saved && !finishing, note != lastDraftSnapshot else { return }
        if store.archive.notes.first(where: { $0.id == note.id }) == note {
            if store.archive.allDrafts.contains(where: { $0.id == note.id }) { _ = store.discardDraft(id: note.id) }
            return
        }
        guard note.hasContent || store.archive.allDrafts.contains(where: { $0.id == note.id }) else { return }
        if store.keepDraft(note) { lastDraftSnapshot = note }
    }
    private func addImage(_ image: UIImage, kind: MosaicAttachment.Kind) {
        do { note.attachments.append(try store.importImage(image, kind: kind)) }
        catch { store.message = error.localizedDescription }
    }
    private func finishRecording() {
        guard let result = audio.stop() else { return }
        do {
            let data = try Data(contentsOf: result.url)
            let attachment = try store.repository.importMedia(data, kind: .audio, extension: "m4a", duration: result.duration)
            note.attachments.append(attachment)
            try? FileManager.default.removeItem(at: result.url)
        } catch { store.message = "Could not attach the recording.\n\(error.localizedDescription)" }
    }
    private func openCamera() async {
        hideKeyboard()
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            store.message = "No camera is available. Import an image from Photos to test in the simulator."
            return
        }
        let allowed = await AVCaptureDevice.requestAccess(for: .video)
        if allowed { sheet = .camera }
        else { store.message = "Camera access is off. Allow Thought Mosaic to use the camera in iPhone Settings." }
    }
    private func handleEntry(_ entry: CaptureEntry) async {
        switch entry {
        case .camera: await openCamera()
        case .screenshot: importedKind = .screenshot; showPhotos = true
        case .direct, .sample: break
        }
    }
}

/// Decode once per attachment, off the UI thread. Typing must not reload full-size photos.
struct AttachmentImage: View {
    let url: URL
    let label: String
    @State private var image: UIImage?
    @State private var loading = true

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 10)).accessibilityLabel(label)
            } else if loading {
                ProgressView().frame(maxWidth: .infinity, minHeight: 130)
            } else {
                Text("Attachment unavailable").font(.caption).padding()
            }
        }
        .task(id: url) {
            image = await Task.detached(priority: .userInitiated) {
                UIImage(contentsOfFile: url.path)?.preparingThumbnail(of: CGSize(width: 1120, height: 440))
            }.value
            loading = false
        }
    }
}
