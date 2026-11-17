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
    @State private var showPhotos = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var importing = false
    @State private var requestingAudio = false
    @State private var showExit = false
    @State private var saved = false
    @State private var reviewing = false
    @State private var openedEntry = false
    @State private var importedKind: MosaicAttachment.Kind = .photo
    @State private var resumeEditingAfterExit = false
    @State private var audioStartTask: Task<Void, Never>?
    @State private var showFiles = false
    @State private var extractingText = false
    @State private var recognizedText = ""
    @State private var pendingTool: String?
    @State private var keyboardVisible = false
    @FocusState private var editingText: Bool
    @FocusState private var editingTitle: Bool
    @State private var editingStructure = false
    let entry: CaptureEntry

    enum Sheet: String, Identifiable { case tags, camera, add, drawing, scan, recognized; var id: String { rawValue } }

    init(note: MosaicNote, entry: CaptureEntry) {
        _note = State(initialValue: note)
        _original = State(initialValue: note)
        self.entry = entry
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Button { if reviewing { reviewing = false } else { requestExit() } } label: { Image("Wf200862IconBack").frame(width:44,height:44).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:16)) }.accessibilityIdentifier("exitEditor").accessibilityLabel("Back")
                    Spacer(); Text(isSavedNote ? "Edit record" : "New record").font(MosaicFont.page); Spacer()
                    Button(action: save) { Group { if reviewing { Image(systemName:"checkmark") } else { Text("Save") } }.font(MosaicFont.label).foregroundStyle(.white).frame(width:76,height:44).background(MosaicTheme.ink,in:RoundedRectangle(cornerRadius:16)) }
                        .disabled(!note.hasContent || audio.isRecording || importing || requestingAudio).accessibilityIdentifier("saveNote").accessibilityLabel(reviewing ? "Confirm and save" : "Save")
                }.padding(.horizontal,20).padding(.top,8).padding(.bottom,20)
                if reviewing { reviewPage } else { editor }
            }
            .background(MosaicTheme.canvas)
            .toolbar(.hidden,for:.navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !reviewing {
                    VStack(spacing:8) {
                        if audio.isRecording { recordingCard }
                        editorToolbar
                        if keyboardVisible || editingText || editingTitle || editingStructure { Button("Dismiss keyboard",systemImage:"keyboard.chevron.compact.down") { hideKeyboard() }.font(MosaicFont.meta).frame(minHeight:30).accessibilityIdentifier("dismissKeyboard") }
                    }.padding(.horizontal,20).padding(.bottom,12).background(MosaicTheme.canvas)
                }
            }
            .alert("Unsaved changes", isPresented: $showExit) {
                Button("Keep draft") { if store.keepDraft(note) { dismiss() } }
                    .accessibilityIdentifier("keepDraft")
                Button(isSavedNote ? "Discard changes" : "Discard record", role: .destructive) {
                    if store.discardDraft(id: note.id) { dismiss() }
                }
                Button("Keep editing", role: .cancel) { editingText = resumeEditingAfterExit }
            } message: { Text("What would you like to do with this record?") }
        }
        .interactiveDismissDisabled()
        .sheet(item: $sheet, onDismiss: { if let tool = pendingTool { pendingTool = nil; performTool(tool) } }) { value in
            switch value {
            case .tags:
                TagSheet(selected: note.tags, recent: store.archive.recentTags, available: store.archive.allTags) { note.tags = $0 }
            case .add: addPanel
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
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardVisible = false }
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
            guard let value else { return }
            if note.hasContent && !saved {
                store.message = "The shortcut is ready. Save or exit this record before starting another."
            } else {
                store.requestedEntry = nil
                if saved { newNote() }
                Task { await handleEntry(value) }
            }
        }
        .onChange(of: scenePhase) { _, value in
            if value == .background && !saved {
                finishRecording()
                if note.hasContent && note != original { _ = store.keepDraft(note) }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in
            if audio.isRecording { finishRecording() }
        }
        .onDisappear { audioStartTask?.cancel(); finishRecording(); audio.stopPlayback() }
    }

    private var editor: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                TextField("To my future self",text:Binding(get:{note.titleText ?? ""},set:{note.titleText=$0}))
                    .font(MosaicFont.title).focused($editingTitle).accessibilityIdentifier("noteTitle")
                Divider().overlay(MosaicTheme.line)
                ForEach(note.attachments) { attachmentCard($0) }
                ZStack(alignment:.topLeading) {
                    if note.text.isEmpty { Text("Write what is on your mind...").foregroundStyle(MosaicTheme.muted).padding(.top,8).padding(.leading,5).allowsHitTesting(false) }
                    TextEditor(text:$note.text).scrollContentBackground(.hidden).frame(minHeight:260)
                        .focused($editingText).accessibilityLabel("Record text").accessibilityIdentifier("thoughtText")
                }.font(MosaicFont.body)
                StructuredNoteEditor(note:$note,focused:{editingStructure=$0})
                if importing { ProgressView("Processing attachment…") }
            }.padding(.horizontal,20).padding(.top,12).padding(.bottom,20).frame(maxWidth:440).frame(maxWidth:.infinity)
        }.scrollDismissesKeyboard(.interactively).accessibilityIdentifier("captureScroll")
    }
    private var reviewPage: some View {
        ScrollView {
            VStack(spacing:28) {
                VStack(alignment:.leading,spacing:20) {
                    Button { reviewing=false;editingTitle=true } label: { Text(note.title).font(MosaicFont.title).frame(maxWidth:.infinity,alignment:.leading) }.buttonStyle(.plain)
                    StructuredNoteContent(note:note)
                    ForEach(note.attachments) { attachmentCard($0) }
                }.padding(20).frame(maxWidth:.infinity,minHeight:365,alignment:.topLeading)
                    .background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:24))
                    .overlay(RoundedRectangle(cornerRadius:24).stroke(MosaicTheme.line)).padding(.horizontal,20)
                VStack(alignment:.leading,spacing:20) {
                    Button { sheet = .tags } label: { HStack(spacing:14) { Image("Wf200862IconTag"); Text("Tags"); Spacer(); Image("Wf200862IconNext") }.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityIdentifier("addTags")
                    TagFlow { ForEach(note.tags,id:\.self) { tag in Button { sheet = .tags } label:{TagChip(text:tag)} }; Button { sheet = .tags } label:{TagChip(text:"+ Add tag")} }.buttonStyle(.plain)

                    Spacer(minLength:80)
                }.padding(.horizontal,20).padding(.top,40).frame(maxWidth:.infinity,alignment:.leading).background(MosaicTheme.subtle,in:UnevenRoundedRectangle(topLeadingRadius:24,topTrailingRadius:24))
            }
        }
    }

    @ViewBuilder private func attachmentCard(_ attachment: MosaicAttachment) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TagChip(text: attachment.label, selected: true)
                Spacer()
                Button("×") {
                    if audio.playingID == attachment.id { audio.stopPlayback() }
                    note.attachments.removeAll { $0.id == attachment.id }
                }.font(.title3).foregroundStyle(.white).frame(width: 44, height: 44)
                    .background(MosaicTheme.secondary, in: RoundedRectangle(cornerRadius: 11))
                    .accessibilityLabel("Remove\(attachment.label)")
            }
            switch attachment.kind {
            case .sample: SampleMaterialView()
            case .audio:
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
            case .file:
                if let url = store.repository.mediaURL(for: attachment) { ShareLink(item: url) { Label(attachment.label, systemImage: "doc") }.padding() }
            case .photo, .screenshot, .drawing:
                if let url = store.repository.mediaURL(for: attachment) {
                    AttachmentImage(url: url, label: attachment.label)
                } else {
                    Text("Attachment unavailable").font(.caption).padding()
                }
            }
        }.padding(10).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(MosaicTheme.line))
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
    private var editorToolbar: some View {
        HStack {
            Menu {
                Picker("Format", selection: Binding(get: { note.textStyle ?? .body }, set: { note.textStyle = $0 })) {
                    ForEach(MosaicTextStyle.allCases, id: \.self) { Text($0.label).tag($0) }
                }
            } label: { Text("Aa").font(.title3) }.accessibilityLabel("Format")
            Spacer()
            Button { note.checklist = (note.checklist ?? []) + [.init()] } label: { Image("EditorKeyboardIconChecklist") }.accessibilityLabel("Checklist").accessibilityIdentifier("addChecklist")
            Spacer()
            Button { if note.table == nil || note.table?.isEmpty == true { note.table = [["", ""], ["", ""]] } } label: { Image("EditorKeyboardIconTable") }.accessibilityLabel("Table").accessibilityIdentifier("addTable")
            Spacer()
            Button {
                hideKeyboard(); requestingAudio=true
                audioStartTask=Task { @MainActor in defer { requestingAudio=false }; do { try await audio.start() } catch is CancellationError {} catch { store.message=error.localizedDescription } }
            } label: { Image("EditorKeyboardIconMic1") }.accessibilityLabel("Record audio").accessibilityIdentifier("recordAudio")
            Spacer()
            Button { hideKeyboard(); sheet = .add } label: { Image("EditorKeyboardIconPlus") }.accessibilityLabel("Add").accessibilityIdentifier("moreMaterials")
        }.padding(.horizontal,18).frame(height:48).background(MosaicTheme.material,in:Capsule())
            .disabled(importing || audio.isRecording || requestingAudio)
    }
    private var addPanel: some View {
        NavigationStack {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 24) {
                ForEach([("image", "Image", "Image"), ("camera", "Camera", "Camera"), ("drawing", "Sketch", "Pen"), ("table", "Table", "Table"), ("file", "Files", "Folder"), ("scan", "Scan", "Scan"), ("ocr", "Extract text", "Text")], id: \.0) { tool in
                    Button { pendingTool = tool.0; sheet = nil } label: { VStack(spacing: 12) { Image("EditorAddIcon" + tool.2).frame(height: 32); Text(tool.1).font(.caption) }.frame(maxWidth: .infinity, minHeight: 70) }.buttonStyle(.plain)
                }
            }.padding().navigationTitle("Add").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { sheet = nil } } }
        }.presentationDetents([.medium])
    }
    private func performTool(_ tool: String) {
        switch tool {
        case "image", "ocr": extractingText = tool == "ocr"; importedKind = .photo; showPhotos = true
        case "camera": Task { await openCamera() }
        case "drawing": sheet = .drawing
        case "table": if note.table == nil || note.table?.isEmpty == true { note.table = [["", ""], ["", ""]] }
        case "file": showFiles = true
        case "scan":
            if VNDocumentCameraViewController.isSupported { sheet = .scan }
            else { store.message = "Document scanning is unavailable. Import a document photo and use Extract text instead." }
        default: break
        }
    }

    private var isSavedNote: Bool { store.archive.notes.contains { $0.id == note.id } }

    private func requestExit() {
        resumeEditingAfterExit = editingText
        hideKeyboard()
        finishRecording()
        audio.stopPlayback()
        if note != original || (note.hasContent && !isSavedNote) { showExit = true }
        else { dismiss() }
    }
    private func save() {
        hideKeyboard()
        audio.stopPlayback()
        if !reviewing { reviewing = true; return }
        if store.save(note) { original = note; saved = true; store.savedSuccessfully = true; dismiss() }
    }
    private func newNote() {
        note = MosaicNote(); original = note; saved = false; reviewing = false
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
