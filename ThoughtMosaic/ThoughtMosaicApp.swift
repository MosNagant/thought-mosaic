import SwiftUI

@main
struct ThoughtMosaicApp: App {
    @StateObject private var store = MosaicStore()
    init() { MosaicFont.register(); MosaicAppShortcuts.updateAppShortcutParameters() }
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
                .tint(MosaicTheme.action)
                .environment(\.colorScheme,.light)
                .environment(\.locale, Locale(identifier: "en_US"))
                .font(MosaicFont.body)
                .foregroundStyle(MosaicTheme.ink)
        }
    }
}

enum CaptureEntry: String { case direct, camera, screenshot, sample }

struct CaptureSession: Identifiable {
    var id = UUID()
    var note: MosaicNote
    var entry: CaptureEntry = .direct
}

private enum HomeRoute: Hashable { case record(UUID), recent, trends }

struct RootView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var launchRouter = MosaicLaunchRouter.shared
    @State private var session: CaptureSession?
    @State private var launched = false
    @State private var savedToast = false
    @State private var darkHeader = true
    @State private var chromeHidden = false
    @State private var overviewOpen = false
    @State private var homePath: [HomeRoute] = []
    @State private var editingSavedRecord = false
    @State private var recordNavigationID = UUID()
    @State private var selectedTab: WorkspaceTab = .record
    var body: some View {
        ZStack(alignment:.bottom) {
          ZStack {
            switch selectedTab {
            case .record:
                NavigationStack(path:$homePath) {
                    RecordHomeView(capture:open,showOverview:{overviewOpen=true})
                        .navigationDestination(for:HomeRoute.self) { route in
                            switch route {
                            case .record(let id): MosaicNoteDetailView(noteID:id,capture:open)
                            case .recent: RecentRecordsView(capture:open)
                            case .trends: OverviewView(capture:open,browse:{selectedTab=$0})
                            }
                        }
                }.id(recordNavigationID)
            case .find: NavigationStack { LibraryView(capture:open) }
            case .boards: NavigationStack { BoardsView(capture:open,openProfile:{selectedTab = .profile}) }
            case .profile: NavigationStack { ProfileView(capture:open, browse:{ selectedTab = $0 }) }
            }
          }.frame(maxWidth:.infinity,maxHeight:.infinity)
          if !chromeHidden { WireframeNavigation(selection: $selectedTab) }
        }
        .toolbar(.hidden, for: .tabBar)
        .onPreferenceChange(WireframeChromeHiddenKey.self) { chromeHidden = $0 }
        .onPreferenceChange(MosaicDarkHeaderKey.self) { darkHeader = $0 == 1 || $0 == 3 }
        .preferredColorScheme(darkHeader && !overviewOpen ? .dark : .light)
        .alert("Notice", isPresented: Binding(get: { store.message != nil && session == nil }, set: { if !$0 { store.message = nil } })) { Button("OK") { store.message = nil } } message: { Text(store.message ?? "") }
        .accessibilityHidden(overviewOpen || savedToast)
        .overlay {
            if savedToast {
                ZStack {
                    Color.black.opacity(0.32).ignoresSafeArea()
                    VStack(spacing:14) {
                        Image(systemName:"checkmark.circle.fill").font(.system(size:34)).foregroundStyle(MosaicTheme.action)
                        Text("Record saved").font(MosaicFont.panel)
                        Text(editingSavedRecord ? "Your changes have been saved." : "View your record in Find.").font(MosaicFont.body).multilineTextAlignment(.center)
                        Button("Done") {savedToast=false;resumePendingEntry()}.buttonStyle(MosaicButtonStyle(primary:true)).accessibilityIdentifier("saveConfirmationDone")
                    }.padding(24).frame(maxWidth:312).background(.white,in:RoundedRectangle(cornerRadius:24))
                        .accessibilityElement(children:.contain).accessibilityAddTraits(.isModal).accessibilityIdentifier("savedToast")
                }
            }
        }
        .overlay {
            HomeOverviewDrawer(isPresented:$overviewOpen,browse:{selectedTab=$0},openRecord:{homePath.append(.record($0))},showRecent:{homePath.append(.recent)},showTrends:{homePath.append(.trends)})
        }
        .fullScreenCover(item: $session, onDismiss: resumePendingEntry) { value in
            CaptureView(note: value.note, entry: value.entry).preferredColorScheme(.light)
        }
        .task {
            guard !launched else { return }
            launched = true
            store.importSharedCaptures()
            if let entry = launchRouter.pending {
                launchRouter.pending = nil
                route(entry)
            }
        }
        .onOpenURL { url in
            guard url.scheme == "thoughtmosaic" else { return }
            let entry = CaptureEntry(rawValue: url.host ?? "") ?? .direct
            route(entry)
        }
        .onReceive(launchRouter.$pending) { entry in
            guard let entry else { return }
            launchRouter.pending = nil
            route(entry)
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { store.importSharedCaptures() } }
    }

    private func route(_ entry: CaptureEntry) {
        launched = true
        if session != nil || savedToast { store.requestedEntry = entry }
        else { open(note: store.archive.draft ?? MosaicNote(), entry: entry) }
    }

    private func open(note: MosaicNote, entry: CaptureEntry) {
        overviewOpen = false
        editingSavedRecord = store.archive.notes.contains { $0.id == note.id }
        let draft = store.archive.allDrafts.first { $0.id == note.id }
        session = CaptureSession(note: draft ?? note, entry: entry)
    }
    private func resumePendingEntry() {
        if store.savedSuccessfully {
            store.savedSuccessfully = false
            if !editingSavedRecord { selectedTab = .record; homePath=[]; recordNavigationID = UUID() }
            savedToast = true
            return
        }

        guard let entry = store.requestedEntry else { return }
        store.requestedEntry = nil
        open(note: store.archive.draft ?? MosaicNote(), entry: entry)
    }
}
