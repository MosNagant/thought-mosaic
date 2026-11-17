import SwiftUI

@main
struct ThoughtMosaicApp: App {
    @StateObject private var store = MosaicStore()
    init() { MosaicFont.register(); MosaicAppShortcuts.updateAppShortcutParameters() }
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
                .tint(MosaicTheme.action)
                .preferredColorScheme(.light)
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

struct RootView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var launchRouter = MosaicLaunchRouter.shared
    @State private var session: CaptureSession?
    @State private var launched = false
    @State private var savedToast = false
    @State private var chromeHidden = false
    @State private var overviewOpen = false
    @State private var overviewSheetOpen = false
    @State private var pendingOverviewDrawer = false
    @State private var pendingOverviewCapture: CaptureSession?
    @State private var editingSavedRecord = false
    @State private var recordNavigationID = UUID()
    @State private var selectedTab: WorkspaceTab = .record
    var body: some View {
        VStack(spacing:0) {
          ZStack {
            switch selectedTab {
            case .record: NavigationStack { RecordHomeView(capture:open, showOverview:{ overviewSheetOpen = true }) }.id(recordNavigationID)
            case .find: NavigationStack { LibraryView(capture:open) }
            case .boards: NavigationStack { BoardsView(capture:open,openProfile:{selectedTab = .profile}) }
            case .profile: NavigationStack { ProfileView(capture:open, browse:{ selectedTab = $0 }) }
            }
          }.frame(maxWidth:.infinity,maxHeight:.infinity)
          if !chromeHidden { WireframeNavigation(selection: $selectedTab) }
        }
        .toolbar(.hidden, for: .tabBar)
        .onPreferenceChange(WireframeChromeHiddenKey.self) { chromeHidden = $0 }
        .alert("Notice", isPresented: Binding(get: { store.message != nil && session == nil }, set: { if !$0 { store.message = nil } })) { Button("OK") { store.message = nil } } message: { Text(store.message ?? "") }
        .overlay(alignment:.bottom) { if savedToast { Text("Saved successfully").font(MosaicFont.label).padding(.horizontal,24).padding(.vertical,14).background(MosaicTheme.ink,in:Capsule()).foregroundStyle(.white).padding(.bottom,112).accessibilityIdentifier("savedToast") } }
        .accessibilityHidden(overviewOpen)
        .overlay { HomeOverviewDrawer(isPresented: $overviewOpen, capture: open, browse: { selectedTab = $0 }, compare: { overviewOpen = false; overviewSheetOpen = true }) }
        .sheet(isPresented: $overviewSheetOpen, onDismiss: {
            if let pending = pendingOverviewCapture {
                pendingOverviewCapture = nil
                open(note: pending.note, entry: pending.entry)
            } else if pendingOverviewDrawer {
                pendingOverviewDrawer = false
                overviewOpen = true
            }
        }) {
            HomeOverviewSheet(capture: open, browse: { tab in overviewSheetOpen = false; selectedTab = tab }, compare: {
                pendingOverviewDrawer = true
                overviewSheetOpen = false
            })
        }
        .fullScreenCover(item: $session, onDismiss: resumePendingEntry) { value in
            CaptureView(note: value.note, entry: value.entry)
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
        if session != nil { store.requestedEntry = entry }
        else { open(note: store.archive.draft ?? MosaicNote(), entry: entry) }
    }

    private func open(note: MosaicNote, entry: CaptureEntry) {
        if overviewSheetOpen {
            pendingOverviewDrawer = false
            pendingOverviewCapture = CaptureSession(note: note, entry: entry)
            overviewSheetOpen = false
            return
        }
        overviewOpen = false
        editingSavedRecord = store.archive.notes.contains { $0.id == note.id }
        let draft = store.archive.allDrafts.first { $0.id == note.id }
        session = CaptureSession(note: draft ?? note, entry: entry)
    }
    private func resumePendingEntry() {
        if store.savedSuccessfully {
            store.savedSuccessfully = false
            if !editingSavedRecord { selectedTab = .record; recordNavigationID = UUID() }
            savedToast = true
            Task { try? await Task.sleep(for:.seconds(3)); savedToast = false }
        }

        guard let entry = store.requestedEntry else { return }
        store.requestedEntry = nil
        open(note: store.archive.draft ?? MosaicNote(), entry: entry)
    }
}
