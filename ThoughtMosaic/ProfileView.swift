import SwiftUI
import PhotosUI
import Charts
import UniformTypeIdentifiers

struct ProfileView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dynamicTypeSize) private var typeSize
    let capture:(MosaicNote,CaptureEntry)->Void
    let browse:(WorkspaceTab)->Void
    private var profile:MosaicProfile {store.archive.profile ?? MosaicProfile()}
    var body: some View {
        GeometryReader { geometry in
        let compact = geometry.size.height < 700 && !typeSize.isAccessibilitySize
        let ringSize:CGFloat = compact ? 100 : 136
        let avatarSize = ringSize * 116 / 136
        ScrollView {
            VStack(spacing:0) {
                VStack(spacing:0) {
                    HStack {
                        Text("Thoughtmosaic").font(MosaicFont.label)
                        Spacer()
                        Image("Record2ProfileCoin").resizable().scaledToFit().frame(width:18,height:18)
                        Text("120").font(MosaicFont.meta)
                        NavigationLink {DataPrivacyView()} label:{Image("HiFiSettings").resizable().scaledToFit().frame(width:22,height:22).frame(width:44,height:44)}.accessibilityLabel("Settings")
                    }.padding(.top,4)
                    Text(profile.name).font(MosaicFont.page).multilineTextAlignment(.center).padding(.top,compact ? 8 : 12)
                    Text(profile.handle.isEmpty ? "@mosaic" : "@"+profile.handle).font(MosaicFont.meta).foregroundStyle(.white.opacity(0.8)).padding(.top,4)
                    NavigationLink {EditProfileView(profile:profile)} label:{
                        ZStack {
                            Circle().stroke(.white.opacity(0.25),lineWidth:6)
                            Circle().trim(from:0,to:CGFloat(profile.completion)/100).stroke(.white,style:StrokeStyle(lineWidth:6,lineCap:.round)).rotationEffect(.degrees(-90))
                            if let avatar=profile.avatar,let url=store.repository.mediaURL(for:avatar) {
                                AttachmentImage(url:url,label:"Profile photo").frame(width:avatarSize,height:avatarSize).clipShape(Circle())
                            } else {Image("Record2ProfileAvatar").resizable().scaledToFit().frame(width:avatarSize,height:avatarSize)}
                        }.frame(width:ringSize,height:ringSize)
                    }.buttonStyle(.plain).accessibilityLabel("Edit profile").accessibilityValue("Profile completion \(profile.completion) percent").padding(.top,compact ? 10 : 14).padding(.bottom,10)
                }.padding(.horizontal,20).foregroundStyle(.white).background(MosaicTheme.dark)
                VStack(alignment:.leading,spacing:0) {
                    Text(profile.completion == 100 ? "Your profile" : "Complete your profile").font(MosaicFont.page).padding(.top,compact ? 12 : 20).padding(.bottom,compact ? 8 : 12)
                    NavigationLink {EditProfileView(profile:profile)} label:{
                        HStack(spacing:12) {
                            Image("HiFiProfileUser").resizable().scaledToFit().frame(width:22,height:22).frame(width:48,height:48).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:16))
                            VStack(alignment:.leading,spacing:5) {Text("Add personal details").font(MosaicFont.label);Text("Photo, bio and basic info").font(MosaicFont.meta)}
                            Spacer(minLength:0)
                            Text(profile.completion == 100 ? "Edit" : "Complete").font(MosaicFont.meta).foregroundStyle(.white).padding(.horizontal,9).padding(.vertical,7).background(MosaicTheme.dark,in:Capsule())
                        }.padding(.horizontal,12).padding(.vertical,14).background(MosaicTheme.yellow,in:RoundedRectangle(cornerRadius:20))
                    }.buttonStyle(.plain).accessibilityIdentifier("editProfileLink").padding(.bottom,compact ? 12 : 20)
                    VStack(spacing:compact ? 6 : 8) {
                        profileLink("Record overview",asset:"HiFiChart",count:store.archive.notes.count) {OverviewView(capture:capture,browse:browse)}
                        profileLink("Tag management",asset:"HiFiTag",count:store.archive.allTags.count) {TagManagementView(capture:capture)}
                        profileLink("Recently deleted",asset:"HiFiTrash") {TrashView()}
                        profileLink("Data and privacy",asset:"HiFiShield") {DataPrivacyView()}
                    }
                }.padding(.horizontal,20).padding(.bottom,8).frame(maxWidth:.infinity).background(.white,in:UnevenRoundedRectangle(topLeadingRadius:30,topTrailingRadius:30))
            }.background(MosaicTheme.dark).frame(maxWidth:440).frame(maxWidth:.infinity)
        }.contentMargins(.bottom,94,for:.scrollContent).scrollBounceBehavior(.basedOnSize).toolbar(.hidden,for:.navigationBar)
            .background(.white,ignoresSafeAreaEdges:[]).background(MosaicTheme.dark.ignoresSafeArea(edges:.top))
            .preference(key:MosaicDarkHeaderKey.self,value:1)
        }
    }
    private func profileLink<Content:View>(_ title:String,asset:String,count:Int?=nil,@ViewBuilder destination:()->Content)->some View {
        NavigationLink(destination:destination) {
            HStack(spacing:14) {
                Image(asset).resizable().scaledToFit().frame(width:20,height:20)
                Text(title).font(MosaicFont.label)
                Spacer()
                if let count {Text("\(count)").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)}
                Image("HiFiNext").resizable().scaledToFit().frame(width:18,height:18)
            }.padding(.horizontal,14).frame(height:48).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(MosaicTheme.line,lineWidth:1))
        }.buttonStyle(.plain).accessibilityLabel(title)
    }
}
private extension MosaicProfile {
    var completion: Int { (name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : 30) + (handle.isEmpty ? 0 : 30) + (bio.isEmpty ? 0 : 20) + (avatar == nil ? 0 : 20) }
}
struct EditProfileView: View {
    @EnvironmentObject private var store:MosaicStore
    @Environment(\.dismiss) private var dismiss
    @State var profile:MosaicProfile
    @State private var photo:PhotosPickerItem?
    @State private var importing=false
    private var canSave:Bool {!importing && !profile.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}
    var body:some View {
        let avatarURL = profile.avatar.flatMap { store.repository.mediaURL(for: $0) }
        return ScrollView {
            VStack(spacing:0) {
                VStack(spacing:12) {
                    PhotosPicker(selection:$photo,matching:.images) {
                        ZStack(alignment:.bottomTrailing) {
                            Group {
                                if let url = avatarURL {AttachmentImage(url:url,label:"Profile photo")}
                                else {Image("HiFiProfileAvatar").resizable().scaledToFit()}
                            }.frame(width:112,height:112).clipShape(Circle())
                            Image(systemName:"camera").font(.system(size:17,weight:.semibold)).foregroundStyle(MosaicTheme.dark).frame(width:32,height:32).background(MosaicTheme.yellow,in:Circle()).offset(x:5,y:-2)
                        }
                    }.accessibilityLabel("Change photo")
                    PhotosPicker("Change photo",selection:$photo,matching:.images).font(MosaicFont.label).foregroundStyle(.white)
                    if profile.avatar != nil {Button("Remove photo",role:.destructive) {profile.avatar=nil}.font(MosaicFont.meta)}
                }.padding(.top,20).padding(.bottom,18).frame(maxWidth:.infinity).background(MosaicTheme.dark)
                VStack(alignment:.leading,spacing:18) {
                    profileField("Name",placeholder:"Your name",text:$profile.name).accessibilityIdentifier("profileName")
                    profileField("Account ID",placeholder:"liuluyao",text:$profile.handle)
                    VStack(alignment:.leading,spacing:8) {
                        Text("Bio").font(MosaicFont.label)
                        VStack {
                            TextField("Write a little about yourself...",text:$profile.bio,axis:.vertical).lineLimit(3...5).onChange(of:profile.bio) {_,v in profile.bio=String(v.prefix(100))}
                            Text("\(profile.bio.count)/100").font(MosaicFont.meta).frame(maxWidth:.infinity,alignment:.trailing)
                        }.padding(12).frame(minHeight:100,alignment:.top).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(MosaicTheme.line,lineWidth:1))
                    }
                    Text("Complete your profile").font(MosaicFont.label).padding(.top,24)
                    HStack(spacing:16) {ProgressView(value:Double(profile.completion),total:100).tint(MosaicTheme.blue);Text("\(profile.completion)%").font(MosaicFont.meta)}.padding(.horizontal,12)
                    Button("Save changes",action:save).buttonStyle(MosaicButtonStyle(primary:true)).disabled(!canSave).accessibilityIdentifier("saveProfile").padding(.top,32)
                }.padding(20).frame(maxWidth:.infinity).background(.white,in:UnevenRoundedRectangle(topLeadingRadius:32,topTrailingRadius:32))
            }.background(MosaicTheme.dark).frame(maxWidth:440).frame(maxWidth:.infinity)
        }.scrollDismissesKeyboard(.interactively).background(.white).highFidelityPage("Edit profile",trailingTitle:"Save",trailingAction:{if canSave {save()}})
            .onChange(of:photo) {_,value in
                guard let value else {return};importing=true
                Task {@MainActor in
                    defer {importing=false;photo=nil}
                    do {guard let data=try await value.loadTransferable(type:Data.self),let image=UIImage(data:data) else {throw MosaicError.invalidAttachment};profile.avatar=try store.importImage(image)}
                    catch {store.message=error.localizedDescription}
                }
            }
    }
    private func save() {
        profile.name=String(profile.name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(80))
        if store.update({$0.profile=profile}) {dismiss()}
    }
    private func profileField(_ title:String,placeholder:String,text:Binding<String>)->some View {
        VStack(alignment:.leading,spacing:8) {
            Text(title).font(MosaicFont.label)
            TextField(placeholder,text:text).textInputAutocapitalization(title == "Account ID" ? .never : .words)
                .padding(.horizontal,12).frame(height:44).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(MosaicTheme.line,lineWidth:1))
        }
    }
}

struct OverviewView: View {
    @EnvironmentObject private var store:MosaicStore
    @State private var boards=false
    let capture:(MosaicNote,CaptureEntry)->Void
    var onClose:(()->Void)?=nil
    let browse:(WorkspaceTab)->Void
    var showsHeader=true
    var compare:(()->Void)?=nil
    private let calendar=Calendar.current
    private var monthly:[(date:Date,count:Int)] {
        let now=calendar.date(from:calendar.dateComponents([.year,.month],from:.now))!
        let dates=boards ? store.archive.visibleBoards.map(\.createdAt) : store.archive.notes.map(\.createdAt)
        return (-5...0).map {offset in let month=calendar.date(byAdding:.month,value:offset,to:now)!;return (month,dates.filter {calendar.isDate($0,equalTo:month,toGranularity:.month)}.count)}
    }
    var body:some View {
        if showsHeader {content.highFidelityPage("Record overview",subtitle:"Look back on your inspiration")}
        else {content}
    }
    private var content:some View {
        ScrollView {
            VStack(spacing:0) {
                if let compare {Button("Try bottom sheet",action:compare).accessibilityIdentifier("tryBottomOverview")}
                ZStack(alignment:.topLeading) {
                    Button {boards.toggle()} label:{
                        VStack(alignment:.leading,spacing:0) {
                            Text(boards ? "Records" : "Boards").font(MosaicFont.page)
                            Text("\(boards ? store.archive.notes.count : store.archive.visibleBoards.count)").font(MosaicFont.text(28,"Bold",relativeTo:.title))
                            Text(boards ? "Saved records" : "Inspiration boards").font(MosaicFont.meta)
                            Spacer(minLength:0)
                        }.padding(.horizontal,22).padding(.top,10).frame(width:212,height:192,alignment:.topLeading)
                            .background {Image("HiFiOverviewRear").resizable().frame(width:216,height:196)}
                    }.buttonStyle(.plain).frame(maxWidth:.infinity,alignment:.trailing)
                        .accessibilityLabel(boards ? "Show records overview" : "Show boards overview").accessibilityIdentifier("overviewSwitchKind")
                    VStack(alignment:.leading,spacing:0) {
                        Text(boards ? "Boards" : "Records").font(MosaicFont.page)
                        Text("\(boards ? store.archive.visibleBoards.count : store.archive.notes.count)").font(MosaicFont.text(38,"Bold",relativeTo:.largeTitle))
                        Text(boards ? "Inspiration boards" : "Saved records").font(MosaicFont.label)
                    }.padding(.horizontal,34).padding(.top,16).frame(maxWidth:.infinity,minHeight:126,alignment:.topLeading).padding(.top,54)
                        .background(alignment:.top) {Image("HiFiOverviewFront").resizable().frame(height:652).offset(y:54)}
                        .allowsHitTesting(false)
                }.frame(height:180).clipped()
                VStack(alignment:.leading,spacing:18) {
                    HStack {
                        Text(boards ? "New boards by month" : "Monthly record trend").font(MosaicFont.page)
                        Spacer(minLength:4)
                        Text("Last 6 months").font(MosaicFont.text(12,relativeTo:.caption)).padding(.horizontal,10).frame(height:28).background(MosaicTheme.subtle,in:Capsule())
                    }
                    Chart(Array(monthly.enumerated()),id:\.offset) { index,item in
                        BarMark(x:.value("Month",item.date,unit:.month),y:.value("Count",item.count))
                            .foregroundStyle(index == 5 ? MosaicTheme.dark : MosaicTheme.palette[index]).cornerRadius(4)
                    }.frame(height:150).chartYAxis {AxisMarks(position:.leading)}
                        .chartXAxis {AxisMarks(values:.stride(by:.month)) {AxisValueLabel(format:.dateTime.month(.abbreviated))}}
                }.padding(16).frame(maxWidth:.infinity).background(.white,in:RoundedRectangle(cornerRadius:24)).overlay(RoundedRectangle(cornerRadius:24).stroke(MosaicTheme.line,lineWidth:1))
                if boards {boardActivity} else {activity}
            }.padding(.horizontal,20).padding(.bottom,24).frame(maxWidth:440).frame(maxWidth:.infinity)
        }.background(alignment:.top) {VStack(spacing:0) {MosaicTheme.dark.frame(height:42);Color.white}}
    }
    private var boardActivity:some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {Text("Items across boards").font(MosaicFont.page);Spacer();Text("\(store.archive.visibleBoards.count) boards").font(MosaicFont.meta).padding(.horizontal,12).padding(.vertical,5).background(MosaicTheme.subtle,in:Capsule())}
            let items=store.archive.visibleBoards
            if items.count >= 3 {
                HStack(spacing:8) {
                    boardTile(items[0],index:0,height:108)
                    VStack(spacing:8) {boardTile(items[1],index:1,height:50);boardTile(items[2],index:2,height:50)}.frame(maxWidth:.infinity)
                }
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:3),spacing:8) {
                    ForEach(Array(items.dropFirst(3).enumerated()),id:\.element.id) {index,board in boardTile(board,index:index+3,height:74)}
                }
            } else {
                HStack(spacing:8) {ForEach(Array(items.enumerated()),id:\.element.id) {index,board in boardTile(board,index:index,height:96)}}
            }
            if store.archive.visibleBoards.isEmpty {Text("No boards yet").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)}
            Button {browse(.boards)} label:{Label("View my boards",systemImage:"folder").frame(maxWidth:.infinity,alignment:.leading)}.buttonStyle(MosaicButtonStyle())
        }.padding(16).background(.white,in:RoundedRectangle(cornerRadius:24)).overlay(RoundedRectangle(cornerRadius:24).stroke(MosaicTheme.line,lineWidth:1))
    }
    private func boardTile(_ board:MosaicBoard,index:Int,height:CGFloat)->some View {
        VStack(alignment:.leading,spacing:height<=50 ? 0 : 3) {
            Text(board.title).font(MosaicFont.text(12,relativeTo:.caption)).lineLimit(height<=50 ? 1 : 2).minimumScaleFactor(0.8)
            HStack(alignment:.bottom) {
                Text("\(board.cards.filter { card in store.archive.notes.contains {$0.id == card.noteID}}.count)").font(MosaicFont.text(height<=50 ? 15 : 17,"Bold",relativeTo:.headline))
                Spacer(minLength:0)
                Circle().fill(MosaicTheme.palette[index%6]).frame(width:10,height:10)
            }
            if height>90 {Spacer(minLength:0)}
        }.padding(.horizontal,12).padding(.vertical,height<=50 ? 4 : 5).frame(maxWidth:.infinity,minHeight:height,maxHeight:height,alignment:.topLeading).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:18))
    }
    private var activity:some View {
        let first=calendar.date(from:calendar.dateComponents([.year,.month],from:.now))!
        let offset=(calendar.component(.weekday,from:first)+5)%7
        let days=calendar.range(of:.day,in:.month,for:first)!.count
        return VStack(alignment:.leading,spacing:18) {
            HStack {Text("Daily recording activity").font(MosaicFont.page);Spacer(minLength:4);Text(first.formatted(.dateTime.month(.abbreviated).year().locale(Locale(identifier:"en_US")))).font(MosaicFont.text(12,relativeTo:.caption)).padding(.horizontal,10).padding(.vertical,5).background(MosaicTheme.subtle,in:Capsule())}
            HStack(alignment:.top,spacing:14) {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:7),spacing:3) {
                    ForEach(Array(["M","T","W","T","F","S","S"].enumerated()),id:\.offset) {_,day in Text(day).font(MosaicFont.meta).frame(height:28)}
                    ForEach(0..<(offset+days),id:\.self) {index in
                        if index<offset {Color.clear.frame(height:26)}
                        else {
                            let date=calendar.date(byAdding:.day,value:index-offset,to:first)!
                            let count=store.archive.notes.filter {calendar.isDate($0.createdAt,inSameDayAs:date)}.count
                            Text("\(index-offset+1)").font(MosaicFont.meta).frame(maxWidth:.infinity,minHeight:26)
                                .foregroundStyle(count>=3 ? .white : MosaicTheme.ink)
                                .background([MosaicTheme.material,MosaicTheme.purple,MosaicTheme.blue,MosaicTheme.dark][min(count,3)],in:RoundedRectangle(cornerRadius:5))
                                .accessibilityLabel("Day \(index-offset+1), \(count) records")
                        }
                    }
                }
                VStack(spacing:6) {Text("Less");ForEach(0..<4,id:\.self) {i in RoundedRectangle(cornerRadius:4).fill([MosaicTheme.material,MosaicTheme.purple,MosaicTheme.blue,MosaicTheme.dark][i]).frame(width:14,height:14)};Text("More")}.font(MosaicFont.text(11,relativeTo:.caption2)).padding(.top,34)
            }
            Button {browse(.find)} label:{Label("View all records",systemImage:"square.and.pencil").frame(maxWidth:.infinity,alignment:.leading)}.buttonStyle(MosaicButtonStyle())
        }.padding(16).background(.white,in:RoundedRectangle(cornerRadius:24)).overlay(RoundedRectangle(cornerRadius:24).stroke(MosaicTheme.line,lineWidth:1))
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
            VStack(spacing:0) {
                HStack(spacing:20) {
                    tagStat(store.archive.allTags.count,label:"Tags created",icon:"HiFiTag")
                    tagStat(store.archive.notes.reduce(0) {$0+$1.tags.count},label:"Linked records",icon:"Wf2001851IconLayers")
                }.padding(16).frame(maxWidth:.infinity).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:20)).overlay(RoundedRectangle(cornerRadius:20).stroke(.white.opacity(0.16),lineWidth:1)).padding(.horizontal,20).padding(.top,18).padding(.bottom,12)
                VStack(alignment:.leading,spacing:16) {
                    HStack {Image("FindIconSearch1");TextField("Search tags",text:$query)}.padding(.horizontal,14).frame(height:48).background(MosaicTheme.subtle,in:Capsule())
                    if editMode {
                        HStack(spacing:12) {
                            Image(systemName:"pencil.line").font(.system(size:23))
                            VStack(alignment:.leading,spacing:5) {Text("Edit mode").font(MosaicFont.label);Text("Rename, remove or reorder tags.").font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted)}
                            Spacer(minLength:0)
                            Button("Done",action:toggleEditing).font(MosaicFont.label).foregroundStyle(.white).padding(.horizontal,14).frame(height:36).background(MosaicTheme.dark,in:Capsule()).frame(minHeight:44)
                        }.padding(12).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:18))
                    }
                    HStack {
                        Button(mostUsed ? "All tags" : "All tags\(editMode ? " (\(tags.count))" : "")") {mostUsed=false}.font(MosaicFont.page)
                        Spacer()
                        Button("Most used") {mostUsed.toggle()}.font(MosaicFont.meta).accessibilityAddTraits(mostUsed ? .isSelected : [])
                    }.padding(.top,8)
                    ForEach(tags,id:\.self) { tag in
                        HStack(spacing:8) {
                            if editMode {
                                Button {var order=store.archive.allTags;if let i=order.firstIndex(of:tag),i>0 {order.swapAt(i,i-1);store.update {$0.customTags=order}}} label:{Image("Wf2001921IconGrip").frame(width:20,height:36)}.accessibilityLabel("Move \(tag) up")
                            }
                            HStack(spacing:8) {
                                Image("HiFiTag").resizable().scaledToFit().frame(width:18,height:18)
                                if editMode {TextField("Tag name",text:Binding(get:{tagDrafts[tag] ?? tag},set:{tagDrafts[tag]=$0})).font(MosaicFont.label).accessibilityIdentifier("tag-name-"+tag)}
                                else {Button {linkedTag=tag} label:{Text(tag).font(MosaicFont.label).lineLimit(1).minimumScaleFactor(0.8)}}
                            }.padding(.horizontal,10).frame(minHeight:32).background(MosaicTheme.tagColor(tag).opacity(editMode ? 0.72 : 1),in:Capsule())
                            if !editMode {Spacer(minLength:0)}
                            Text("\(count(tag)) records").font(MosaicFont.text(12,relativeTo:.caption)).fixedSize()
                            if editMode {Button {editing=tag;deleting=true} label:{Image("Wf2001921IconMinus").frame(width:28,height:40)}.accessibilityLabel("Remove \(tag)")}
                            else {Button {linkedTag=tag} label:{Image("HiFiNext").resizable().scaledToFit().frame(width:18,height:18).frame(width:28,height:40)}.accessibilityLabel("View records tagged \(tag)")}
                        }.padding(.horizontal,6).frame(minHeight:46).background(MosaicTheme.subtle,in:RoundedRectangle(cornerRadius:14))
                            .contextMenu {if !editMode {Button("Rename") {editing=tag;name=tag;prompt=true}};Button("View linked records") {linkedTag=tag}}
                    }
                    if editMode {
                        Button {editing=nil;name="";prompt=true} label:{Label("Add tag",systemImage:"plus").frame(maxWidth:.infinity,minHeight:44)}.font(MosaicFont.label).overlay(RoundedRectangle(cornerRadius:16).stroke(MosaicTheme.line,lineWidth:1))
                    }
                    Button("Show all tags (\(store.archive.allTags.count))") {query="";mostUsed=false}.font(MosaicFont.meta).foregroundStyle(MosaicTheme.muted).frame(maxWidth:.infinity,minHeight:44)
                }.padding(20).background(.white,in:UnevenRoundedRectangle(topLeadingRadius:32,topTrailingRadius:32))
            }.background(MosaicTheme.dark).frame(maxWidth:440).frame(maxWidth:.infinity)
        }.sheet(isPresented: Binding(get: { linkedTag != nil }, set: { if !$0 { linkedTag = nil } }), onDismiss: { if let pendingCapture { self.pendingCapture = nil; capture(pendingCapture.note, pendingCapture.entry) } }) { NavigationStack { List(store.archive.records(tag: linkedTag ?? "")) { note in NavigationLink { MosaicNoteDetailView(noteID: note.id, capture: { value, entry in pendingCapture = CaptureSession(note: value, entry: entry); linkedTag = nil }) } label: { Text(note.title) } }.navigationTitle(linkedTag ?? "Linked records").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { linkedTag = nil } } } } }.highFidelityPage("Tag management",trailingTitle:editMode ? "Done" : "Edit",trailingAction:toggleEditing)
            .alert(editing == nil ? "New tag" : "Rename tag", isPresented: $prompt) { TextField("Tag name", text: $name); Button("Save") { if let value = MosaicNote.normalizedTags([name]).first { store.update { if let editing { $0.renameTag(editing, to: value) } else { $0.customTags = MosaicNote.normalizedTags(($0.customTags ?? []) + [value]) } } } }; Button("Cancel", role: .cancel) {} } message: { Text("Matching tags will merge. Your records are kept.") }
            .alert("Remove this tag？", isPresented: $deleting) { Button("Remove tag", role: .destructive) { if let editing, store.update({ $0.renameTag(editing, to: nil) }) { tagDrafts.removeValue(forKey: editing) } }; Button("Cancel", role: .cancel) {} } message: { Text("Remove this tag from records without deleting their content.") }
    }
    private func toggleEditing() {
        if editMode {
            guard tagDrafts.values.allSatisfy({ !MosaicNote.normalizedTags([$0]).isEmpty }) else {
                store.message = "Tag names cannot be empty. Enter a name or use Remove to delete a tag."
                return
            }
            guard store.update({ $0.renameTags(tagDrafts) }) else { return }
            tagDrafts = [:]
            editMode = false
        } else {
            tagDrafts = Dictionary(uniqueKeysWithValues: store.archive.allTags.map { ($0, $0) })
            editMode = true
        }
    }
    private func tagStat(_ count:Int,label:String,icon:String)->some View {
        HStack(spacing:12) {
            Image(icon).renderingMode(.template).resizable().scaledToFit().frame(width:22,height:22).foregroundStyle(label == "Tags created" ? MosaicTheme.yellow : MosaicTheme.mint)
            VStack(alignment:.leading,spacing:3) {Text("\(count)").font(MosaicFont.title).foregroundStyle(label == "Tags created" ? MosaicTheme.yellow : MosaicTheme.mint);Text(label).font(MosaicFont.meta)}
        }.foregroundStyle(.white).frame(maxWidth:.infinity,alignment:.leading)
    }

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
