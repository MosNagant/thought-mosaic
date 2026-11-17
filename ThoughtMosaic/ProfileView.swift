import SwiftUI
import PhotosUI
import Charts
import UniformTypeIdentifiers

struct ProfileView: View {
    @EnvironmentObject private var store: MosaicStore
    let capture: (MosaicNote, CaptureEntry) -> Void
    let browse: (WorkspaceTab) -> Void
    private var profile: MosaicProfile { store.archive.profile ?? MosaicProfile() }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Thoughtmosaic").font(MosaicFont.label)
                    Spacer()
                    Image("Wf2001562IconCoin"); Text("120").font(MosaicFont.meta)
                    NavigationLink { DataPrivacyView() } label: { Image("ProfileIconSettings").frame(width:44,height:44) }.accessibilityLabel("Settings")
                }.frame(height:38)
                VStack(spacing: 6) {
                    Text(profile.name).font(MosaicFont.page)
                    Text(profile.handle.isEmpty ? "@mosaic" : "@" + profile.handle).font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)
                    NavigationLink { EditProfileView(profile:profile) } label: {
                        ZStack {
                            Circle().stroke(MosaicTheme.line,lineWidth:6)
                            Circle().trim(from:0,to:CGFloat(profile.completion)/100).stroke(MosaicTheme.ink,style:StrokeStyle(lineWidth:6,lineCap:.round)).rotationEffect(.degrees(-90))
                            if let avatar=profile.avatar, let url=store.repository.mediaURL(for:avatar) { AttachmentImage(url:url,label:"Profile photo").frame(width:116,height:116).clipShape(Circle()) }
                            else { Image("Wf2001562AvatarPlaceholder") }
                            Text("\(profile.completion)%").font(MosaicFont.meta).padding(.horizontal,10).padding(.vertical,3).background(MosaicTheme.material,in:Capsule()).offset(y:62)
                        }.frame(width:124,height:124).padding(.top,14)
                    }.buttonStyle(.plain)
                }.frame(maxWidth:.infinity).padding(.top,12)
                Text("Complete your profile").font(MosaicFont.page).padding(.top,34).padding(.bottom,12)
                NavigationLink { EditProfileView(profile:profile) } label: {
                    HStack(spacing:12) {
                        Image("ProfileIconUser1").frame(width:48,height:48).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:16))
                        VStack(alignment:.leading,spacing:5) { Text("Add personal details").font(MosaicFont.label);Text("Photo, bio and basic info").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted) }
                        Spacer(minLength:0)
                        Text("Complete").font(MosaicFont.meta).foregroundStyle(.white).padding(.horizontal,9).padding(.vertical,7).background(MosaicTheme.ink,in:Capsule())
                    }.padding(12).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:24))
                }.buttonStyle(.plain).accessibilityIdentifier("editProfileLink").padding(.bottom,20)
                VStack(spacing:4) {
                    profileLink("Record overview",asset:"ProfileIconChart",count:store.archive.notes.count) { OverviewView(capture:capture, browse:browse) }
                    profileLink("Tag management",asset:"ProfileIconTag",count:store.archive.allTags.count) { TagManagementView(capture:capture) }
                    profileLink("Recently deleted",asset:"ProfileIconTrash") { TrashView() }
                    profileLink("Data and privacy",asset:"ProfileIconShield") { DataPrivacyView() }
                }
            }.padding(.horizontal,20).padding(.top,8).padding(.bottom,24).frame(maxWidth:440).frame(maxWidth:.infinity)
        }.toolbar(.hidden,for:.navigationBar).background(MosaicTheme.canvas)
    }
    private func profileLink<Content: View>(_ title:String,asset:String,count:Int?=nil,@ViewBuilder destination:()->Content)->some View {
        NavigationLink(destination:destination) {
            HStack(spacing:14) { Image(asset);Text(title).font(MosaicFont.label);Spacer();if let count {Text("\(count)").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)};Image("ProfileIconNext1") }
                .padding(.horizontal,14).frame(height:40).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:20))
        }.buttonStyle(.plain).accessibilityLabel(title)
    }
}
private extension MosaicProfile {
    var completion: Int { (name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : 30) + (handle.isEmpty ? 0 : 30) + (bio.isEmpty ? 0 : 20) + (avatar == nil ? 0 : 20) }
}
struct EditProfileView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @State var profile: MosaicProfile
    @State private var photo: PhotosPickerItem?
    @State private var importing = false
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                VStack(spacing:12) {
                    ZStack {
                        Circle().fill(MosaicTheme.material).frame(width:112,height:112)
                        if let avatar=profile.avatar,let url=store.repository.mediaURL(for:avatar) {AttachmentImage(url:url,label:"Profile photo").frame(width:112,height:112).clipShape(Circle())}
                        else {Image("Wf2001612AvatarPlaceholder")}
                    }
                    PhotosPicker("Change photo",selection:$photo,matching:.images).font(MosaicFont.label)
                    if profile.avatar != nil {Button("Remove photo",role:.destructive) {profile.avatar=nil}.font(MosaicFont.meta)}
                }.frame(maxWidth:.infinity).padding(.bottom,8)
                profileField("Name",placeholder:"Your name",text:$profile.name).accessibilityIdentifier("profileName")
                profileField("Account ID",placeholder:"liuluyao",text:$profile.handle)
                VStack(alignment:.leading,spacing:8) { Text("Bio").font(MosaicFont.label);TextField("Write a little about yourself...",text:$profile.bio,axis:.vertical).lineLimit(3...5).padding(12).frame(minHeight:100,alignment:.top).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:12)).onChange(of:profile.bio) {_,v in profile.bio=String(v.prefix(100))};Text("\(profile.bio.count)/100").font(MosaicFont.meta).frame(maxWidth:.infinity,alignment:.trailing) }
                HStack {Text("Profile completion");Spacer();Text("\(profile.completion)%")}.font(MosaicFont.label)
                Button("Save changes") {profile.name=String(profile.name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(80));if store.update({$0.profile=profile}) {dismiss()}}.buttonStyle(MosaicButtonStyle(primary:true)).disabled(importing || profile.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).accessibilityIdentifier("saveProfile")
            }.padding(.horizontal,20).padding(.bottom,30).frame(maxWidth:402).frame(maxWidth:.infinity)
        }.background(.white).wireframePage("Edit profile")
            .onChange(of: photo) { _, value in guard let value else { return }; importing = true; Task { @MainActor in defer { importing = false; photo = nil }; do { guard let data = try await value.loadTransferable(type: Data.self), let image = UIImage(data: data) else { throw MosaicError.invalidAttachment }; profile.avatar = try store.importImage(image) } catch { store.message = error.localizedDescription } } }
    }
    private func profileField(_ title:String,placeholder:String,text:Binding<String>) -> some View {VStack(alignment:.leading,spacing:8) {Text(title).font(MosaicFont.label);TextField(placeholder,text:text).textInputAutocapitalization(title == "Account ID" ? .never : .words).padding(.horizontal,12).frame(height:44).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:12))}}

}

struct OverviewView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var boards = false
    let capture: (MosaicNote, CaptureEntry) -> Void
    var onClose: (() -> Void)? = nil
    let browse: (WorkspaceTab) -> Void
    var showsHeader = true
    var compare: (() -> Void)? = nil
    private let calendar = Calendar.current
    private var monthly: [(date: Date, count: Int)] {
        let now = calendar.date(from: calendar.dateComponents([.year,.month], from: .now))!
        let dates = boards ? store.archive.visibleBoards.map(\.createdAt) : store.archive.notes.map(\.createdAt)
        return (-5...0).map { offset in let month = calendar.date(byAdding: .month, value: offset, to: now)!; return (month, dates.filter { calendar.isDate($0, equalTo: month, toGranularity: .month) }.count) }
    }
    var body: some View {
        if showsHeader {
            content.wireframePage("Record overview", onClose: onClose).background(MosaicTheme.canvas)
        } else { content.background(MosaicTheme.canvas) }
    }
    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let compare {
                    Button("Try bottom sheet", action:compare).font(MosaicFont.meta)
                        .frame(minHeight:44).accessibilityIdentifier("tryBottomOverview")
                }
                HStack { stat("Record", count: store.archive.notes.count, selected: !boards) { boards = false }; stat("Boards", count: store.archive.visibleBoards.count, selected: boards) { boards = true } }
                VStack(alignment: .leading) {
                    Text(boards ? "New boards by month" : "Monthly record trend").font(.headline); Text("Last six months").font(.caption).foregroundStyle(.secondary)
                    Chart(Array(monthly.enumerated()), id: \.offset) { _, item in BarMark(x: .value("Month", item.date, unit: .month), y: .value("Count", item.count)).foregroundStyle(MosaicTheme.secondary) }.frame(height: 180).chartXAxis { AxisMarks(values: .stride(by: .month)) { AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
                }.padding(18).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24))
                if boards {
                    VStack(alignment: .leading, spacing: 14) { Text("Items across boards").font(.headline); ForEach(store.archive.visibleBoards) { board in HStack { Text(board.title).lineLimit(1); Spacer(); Text("\(board.cards.filter { c in store.archive.notes.contains { $0.id == c.noteID } }.count)").monospacedDigit() } }; if store.archive.visibleBoards.isEmpty { Text("No boards yet").foregroundStyle(.secondary) } }.padding(18).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24))
                    Button("View my boards") { browse(.boards) }.buttonStyle(MosaicButtonStyle())
                } else {
                    activity
                    Button("View all records") { browse(.find) }.buttonStyle(MosaicButtonStyle())
                }
            }.padding(20)
        }
    }
    private func stat(_ text: String, count: Int, selected: Bool, action: @escaping () -> Void) -> some View { Button(action: action) { VStack(alignment: .leading, spacing: 6) { Text(text).font(.headline); Text("\(count)").font(.largeTitle.bold()) }.frame(maxWidth: .infinity, alignment: .leading).padding(20).frame(height:160).background {Image(selected ? "Wf2001644FrontFolderContinuousBody" : "Wf2001644RearFolderRaisedTab").resizable()}.clipped().contentShape(Rectangle()) }.buttonStyle(.plain) }
    private var activity: some View {
        let first = calendar.date(from: calendar.dateComponents([.year,.month], from: .now))!
        let offset = (calendar.component(.weekday, from: first) + 5) % 7
        let days = calendar.range(of: .day, in: .month, for: first)!.count
        return VStack(alignment: .leading, spacing: 14) {
            Text("Daily recording activity · \(first.formatted(.dateTime.year().month().locale(Locale(identifier:"en_US"))))").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7)) {
                ForEach(Array(["M","T","W","T","F","S","S"].enumerated()), id: \.offset) { _,day in Text(day).font(.caption) }
                ForEach(0..<(offset + days), id: \.self) { index in
                    if index < offset { Color.clear.frame(height: 32) }
                    else { let date = calendar.date(byAdding: .day, value: index - offset, to: first)!; let count = store.archive.notes.filter { calendar.isDate($0.createdAt, inSameDayAs: date) }.count
                        Text("\(index-offset+1)").font(.caption).frame(maxWidth: .infinity, minHeight: 32).background(Color.gray.opacity(count == 0 ? 0.08 : min(0.65, 0.15 + Double(count) * 0.12)), in: RoundedRectangle(cornerRadius: 7)).accessibilityLabel("Day \(index-offset+1), \(count) records")
                    }
                }
            }; Text("Darker means more records").font(.caption2).foregroundStyle(.secondary)
        }.padding(18).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 24))
    }
}

struct TagManagementView: View {
    let capture: (MosaicNote, CaptureEntry) -> Void
    @State private var linkedTag: String?
    @State private var pendingCapture: CaptureSession?
    @EnvironmentObject private var store: MosaicStore
    @State private var query = ""
    @State private var mostUsed = false
    @State private var editMode = false
    @State private var tagDrafts: [String:String] = [:]
    @State private var editing: String?
    @State private var name = ""
    @State private var prompt = false
    @State private var deleting = false
    private var tags: [String] { let tags = store.archive.allTags.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }; return mostUsed ? tags.sorted { count($0) > count($1) } : tags }
    private func count(_ tag: String) -> Int { store.archive.records(tag:tag).count }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                HStack(spacing:12) {
                    tagStat(store.archive.allTags.count,label:"tags",icon:"ProfileIconTag")
                    tagStat(store.archive.notes.reduce(0) {$0+$1.tags.count},label:"linked records",icon:"Wf2001851IconLayers")
                }
                HStack {Image("FindIconSearch1");TextField("Search tags",text:$query)}.padding(.horizontal,14).frame(height:44).background(MosaicTheme.subtle,in:Capsule())
                HStack {Button("All tags") {mostUsed=false}.font(MosaicFont.label);Button("Most used") {mostUsed=true}.font(MosaicFont.label);Spacer();Button(editMode ? "Done" : "Edit") {if editMode {store.update {archive in for (old,new) in tagDrafts {if !new.trimmingCharacters(in:.whitespaces).isEmpty && old != new {archive.renameTag(old,to:new)}}}} else {tagDrafts=Dictionary(uniqueKeysWithValues:store.archive.allTags.map {($0,$0)})};editMode.toggle()}.font(MosaicFont.label)}
                if editMode {Text("Edit tag names, reorder or remove tags.").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)}
                ForEach(tags,id:\.self) { tag in
                    HStack(spacing:10) {
                        if editMode {Button {var order=store.archive.allTags;if let i=order.firstIndex(of:tag),i>0 {order.swapAt(i,i-1);store.update {$0.customTags=order}}} label:{Image("Wf2001921IconGrip")}.accessibilityLabel("Move \(tag) up")}
                        Image("ProfileIconTag")
                        if editMode {TextField("Tag name",text:Binding(get:{tagDrafts[tag] ?? tag},set:{tagDrafts[tag]=$0})).font(MosaicFont.label)} else {Button {linkedTag=tag} label:{Text(tag).font(MosaicFont.label).frame(maxWidth:.infinity,alignment:.leading)}}
                        Text("\(count(tag))").font(MosaicFont.meta)
                        if editMode {Button {editing=tag;deleting=true} label:{Image("Wf2001921IconMinus")}.accessibilityLabel("Remove \(tag)")}
                        else {Image("Wf2001851IconNext")}
                    }.padding(.horizontal,12).frame(height:45).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:16))
                        .contextMenu {Button("Rename") {editing=tag;name=tag;prompt=true};Button("View linked records") {linkedTag=tag}}
                }
                Button(editMode ? "+ Add tag" : "Show all tags") {if editMode {editing=nil;name="";prompt=true} else {query="";mostUsed=false}}.font(MosaicFont.label).frame(maxWidth:.infinity,minHeight:44).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:16))
            }.padding(.horizontal,20).padding(.bottom,30).frame(maxWidth:402).frame(maxWidth:.infinity)
        }.sheet(isPresented: Binding(get: { linkedTag != nil }, set: { if !$0 { linkedTag = nil } }), onDismiss: { if let pendingCapture { self.pendingCapture = nil; capture(pendingCapture.note, pendingCapture.entry) } }) { NavigationStack { List(store.archive.records(tag: linkedTag ?? "")) { note in NavigationLink { MosaicNoteDetailView(noteID: note.id, capture: { value, entry in pendingCapture = CaptureSession(note: value, entry: entry); linkedTag = nil }) } label: { Text(note.title) } }.navigationTitle(linkedTag ?? "Linked records").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { linkedTag = nil } } } } }.wireframePage("Tag management")
            .alert(editing == nil ? "Tags" : "Rename tag", isPresented: $prompt) { TextField("Tag name", text: $name); Button("Save") { if let value = MosaicNote.normalizedTags([name]).first { store.update { if let editing { $0.renameTag(editing, to: value) } else { $0.customTags = MosaicNote.normalizedTags(($0.customTags ?? []) + [value]) } } } }; Button("Cancel", role: .cancel) {} } message: { Text("Matching tags will merge. Your records are kept.") }
            .alert("Remove this tag？", isPresented: $deleting) { Button("Remove tag", role: .destructive) { if let editing { store.update { $0.renameTag(editing, to: nil) } } }; Button("Cancel", role: .cancel) {} } message: { Text("Remove this tag from records without deleting their content.") }
    }
    private func tagStat(_ count:Int,label:String,icon:String) -> some View {VStack(alignment:.leading,spacing:6) {Image(icon);Text("\(count)").font(MosaicFont.title);Text(label).font(MosaicFont.meta)}.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:20))}

}

struct TrashView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var query = ""
    @State private var days = 30
    @State private var selected = Set<UUID>()
    @State private var selecting = false
    @State private var deleting = false
    private var notes: [MosaicNote] { (store.archive.trash ?? []).filter { (query.isEmpty || ($0.title + $0.tags.joined(separator: " ")).localizedCaseInsensitiveContains(query)) && Date().timeIntervalSince($0.deletedAt ?? .now) < Double(days) * 86400 }.sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) } }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                HStack {Image("FindIconSearch1");TextField("Search deleted ideas",text:$query)}.padding(.horizontal,14).frame(height:48).background(MosaicTheme.subtle,in:Capsule())
                HStack(spacing:8) {ForEach([(30,"All"),(1,"Today"),(7,"This week")],id:\.0) { option in Button {days=option.0} label:{Text(option.1).font(MosaicFont.label).padding(.horizontal,12).frame(height:34).background(days == option.0 ? MosaicTheme.material : .clear,in:Capsule())} };Spacer();Button(selecting ? "Done" : "Select") {selecting.toggle();selected=[]}.font(MosaicFont.meta)}
                HStack(alignment:.top,spacing:12) {ForEach(0..<2) {column in VStack(spacing:12) {ForEach(Array(notes.enumerated()).filter {$0.offset % 2 == column}.map(\.element)) {note in
                    Button { selecting = true; if selected.contains(note.id) {selected.remove(note.id)} else {selected.insert(note.id)} } label:{
                        VStack(alignment:.leading,spacing:8) {RoundedRectangle(cornerRadius:16).fill(MosaicTheme.placeholder).frame(height:column == 0 ? 130 : 104);Text(note.title).font(MosaicFont.label).lineLimit(2);Text("Deleted \(Int(Date().timeIntervalSince(note.deletedAt ?? .now)/86400)) days ago").font(MosaicFont.meta);if selecting {Image(systemName:selected.contains(note.id) ? "checkmark.circle.fill" : "circle")}}
                            .padding(8).frame(maxWidth:.infinity,alignment:.leading).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:24))
                    }.buttonStyle(.plain).accessibilityLabel("Select \(note.title)").contextMenu {Button("Restore record") {store.update {$0.restoreNote(note.id)}};Button("Delete permanently",role:.destructive) {selected=[note.id];deleting=true}}
                }}.frame(maxWidth:.infinity)}}
                if notes.isEmpty {Text("No deleted records").font(MosaicFont.body).foregroundStyle(MosaicTheme.muted).padding(.vertical,50)}
                Label("Deleted records are kept for 30 days.",image:"Wf2002054IconInfo").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)
            }.padding(.horizontal,20).padding(.bottom,30).frame(maxWidth:402).frame(maxWidth:.infinity)
        }.wireframePage("Recently deleted")
            .safeAreaInset(edge: .bottom) { if selecting { HStack { Button("Restore selected (\(selected.count))") { store.update { for id in selected { $0.restoreNote(id) } }; selected = [] }; Spacer(); Button("Delete permanently", role: .destructive) { deleting = true } }.padding().background(.regularMaterial).disabled(selected.isEmpty) } }
            .alert("Delete permanently \(selected.count)  records？", isPresented: $deleting) { Button("Delete permanently", role: .destructive) { for id in selected { store.permanentlyDelete(id) }; selected = [] }; Button("Cancel", role: .cancel) {} } message: { Text("This cannot be undone. Related attachments and board links will also be removed.") }
    }
}

struct MosaicBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
struct DataPrivacyView: View {
    @EnvironmentObject private var store: MosaicStore
    @State private var exporting = false
    @State private var importing = false
    @State private var document: MosaicBackupDocument?
    @State private var backupData: Data?
    @State private var confirmImport = false
    var body: some View {
        VStack(spacing:12) {
            NavigationLink { VStack(alignment:.leading,spacing:20) {Text("Cloud sync · Not connected").font(MosaicFont.panel);Text("This demo keeps records on this device. Export a backup before removing the app.");Button("Import backup") {importing=true}.buttonStyle(MosaicButtonStyle());Text("AI links use a local shared-tag demonstration. No AI service is connected.").font(MosaicFont.meta);Spacer()}.padding(20).wireframePage("Backup and sync") } label:{privacyRow("Backup and sync",icon:"Wf2002156IconCloud")}
            Button {do {document=MosaicBackupDocument(data:try store.repository.backup(store.archive));exporting=true} catch {store.message=error.localizedDescription}} label:{privacyRow("Export my records",icon:"Wf2002156IconDatabase")}.accessibilityIdentifier("exportBackup")
            Spacer()
        }.padding(.horizontal,20).padding(.top,20).buttonStyle(.plain).wireframePage("Data and privacy")
            .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "thought-mosaic-ios-\(Date().formatted(.iso8601.year().month().day()))") { result in if case .failure(let error) = result { store.message = error.localizedDescription } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in do { let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }; if (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) > 100 * 1024 * 1024 { throw MosaicError.invalidAttachment }; backupData = try Data(contentsOf: url); confirmImport = true } catch { store.message = error.localizedDescription } }
            .alert("Import as separate copies？", isPresented: $confirmImport) { Button("Import") { if let backupData, store.importBackup(backupData) { store.message = "Backup imported. Existing records were kept." }; backupData = nil }; Button("Cancel", role: .cancel) { backupData = nil } } message: { Text("Imports separate copies without replacing existing records, drafts or your profile. Maximum backup size: 100 MB.") }
    }
    private func privacyRow(_ title:String,icon:String) -> some View {HStack(spacing:14) {Image(icon);Text(title).font(MosaicFont.label);Spacer();Image("ProfileIconNext1")}.padding(.horizontal,16).frame(height:64).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:20))}

}
