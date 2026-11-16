import AppIntents
import SwiftUI

@MainActor
final class MosaicLaunchRouter: ObservableObject {
    static let shared = MosaicLaunchRouter()
    @Published var pending: CaptureEntry?
}

struct OpenMosaicCaptureIntent: AppIntent {
    static var title: LocalizedStringResource = "Record idea"
    static var description = IntentDescription("Open a new record. Assign this shortcut to Back Tap or the Action button.")
    static var openAppWhenRun: Bool { true }
    #if compiler(>=6.2)
    @available(iOS 26.0, *) static var supportedModes: IntentModes { .foreground }
    #endif
    @MainActor func perform() async throws -> some IntentResult {
        MosaicLaunchRouter.shared.pending = .direct
        return .result()
    }
}

struct OpenMosaicCameraIntent: AppIntent {
    static var title: LocalizedStringResource = "Camera capture"
    static var description = IntentDescription("Open the Thought Mosaic camera and capture an idea.")
    static var openAppWhenRun: Bool { true }
    #if compiler(>=6.2)
    @available(iOS 26.0, *) static var supportedModes: IntentModes { .foreground }
    #endif
    @MainActor func perform() async throws -> some IntentResult {
        MosaicLaunchRouter.shared.pending = .camera
        return .result()
    }
}

struct OpenMosaicScreenshotIntent: AppIntent {
    static var title: LocalizedStringResource = "Import screenshot"
    static var description = IntentDescription("Choose a screenshot from Photos and capture an idea.")
    static var openAppWhenRun: Bool { true }
    #if compiler(>=6.2)
    @available(iOS 26.0, *) static var supportedModes: IntentModes { .foreground }
    #endif
    @MainActor func perform() async throws -> some IntentResult {
        MosaicLaunchRouter.shared.pending = .screenshot
        return .result()
    }
}

struct MosaicAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenMosaicCaptureIntent(),
                    phrases: ["Record an idea with \(.applicationName)"], shortTitle: "Record idea", systemImageName: "square.and.pencil")
        AppShortcut(intent: OpenMosaicCameraIntent(),
                    phrases: ["Camera capture with \(.applicationName)"], shortTitle: "Camera capture", systemImageName: "camera")
        AppShortcut(intent: OpenMosaicScreenshotIntent(),
                    phrases: ["Import screenshot with \(.applicationName)"], shortTitle: "Import screenshot", systemImageName: "photo")
    }
}
