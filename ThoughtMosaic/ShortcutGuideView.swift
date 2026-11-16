import SwiftUI
import AppIntents

struct ShortcutGuideView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
                List {
                    Section("Home screen widget") { Text("Touch and hold the iPhone Home Screen, add the Thought Mosaic widget, then tap Camera capture.") }
                    Section("Screenshot share · A1") {
                        Text("Take a screenshot, open its preview, tap Share, then Thought Mosaic. Add thoughts and tags and save. The capture is imported when you next open the app. Enable Thought Mosaic under More if it is missing.")
                        Text("You can also import a screenshot from Photos. The system screenshot overlay is unchanged; Quick capture demo shows the original prototype interaction.")
                    }
                    Section("Back Tap · B") {
                        BackTapSetupInstructions()
                    }
                    Section("Other shortcuts") {
                        Text("Create Camera capture or Import screenshot shortcuts. Supported iPhones can also assign a shortcut to the Action button in Settings.")
                        Text("If the actions are not indexed yet, use URL and Open URL with thoughtmosaic://direct, thoughtmosaic://camera or thoughtmosaic://screenshot.")
                    }
                    Section("Platform behavior") {
                        Text("Plan B uses iOS Double Back Tap. Ordinary apps cannot register a two- or three-finger global swipe gesture across other apps.")
                    }
                }.navigationTitle("Quick capture").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
