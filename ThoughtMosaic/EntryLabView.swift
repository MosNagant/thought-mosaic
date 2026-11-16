import SwiftUI
import AppIntents
import UIKit

enum EntryPlan: String, CaseIterable, Identifiable {
    case a1 = "A1", a2 = "A2", b = "B", c = "C"
    var id: String { rawValue }
    var title: String {
        switch self { case .a1: return "Capture a screenshot"; case .a2: return "Camera widget"; case .b: return "Double Back Tap"; case .c: return "Open the app" }
    }
    var explanation: String {
        switch self {
        case .a1: return "This simulates the Figma screenshot overlay. On iPhone, use Screenshot, Share, then Thought Mosaic to save an image with your thoughts."
        case .a2: return "This demonstrates the widget. Add the real Thought Mosaic Camera capture widget to the iPhone Home Screen."
        case .b: return "After setup, tap the back of your unlocked iPhone twice to open a record from the Home Screen or another app."
        case .c: return "Tap the app icon below to open a new record. Normal app launch opens Record, where you can add a record or resume a draft."
        }
    }
}

struct EntryLabView: View {
    @EnvironmentObject private var store: MosaicStore
    @Environment(\.dismiss) private var dismiss
    @State private var plan = EntryPlan.a1
    @State private var screenshot: UIImage?
    @State private var cameraStep = false
    @State private var error: String?
    @State private var opened = false
    let capture: (MosaicNote, CaptureEntry) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Picker("Quick capture plans", selection: $plan) {
                        ForEach(EntryPlan.allCases) { item in Text(item.rawValue).tag(item) }
                    }.pickerStyle(.segmented).accessibilityIdentifier("entryPlanPicker")
                    Text("Plan \(plan.rawValue) · \(plan.title)").font(.title3.bold())
                    Text(plan == .b ? "iPhone shortcut · Setup required" : "Interactive prototype")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(plan.explanation).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    scene.padding(16).frame(maxWidth: 390, alignment: .leading)
                        .background(.white, in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(MosaicTheme.line))
                        .frame(maxWidth: .infinity)
                }.padding(20)
            }
            .background(MosaicTheme.subtle)
            .navigationTitle("Quick capture demo").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
            .onChange(of: plan) { _, _ in
                screenshot = nil; cameraStep = false; opened = false
            }
            .alert("Notice", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }

    @ViewBuilder private var scene: some View {
        switch plan {
        case .a1:
            VStack(alignment: .leading, spacing: 12) {
                BrowsingPrototype()
                Text("An idea worth keeping appears here.").font(.subheadline)
                if let screenshot {
                    Image(uiImage: screenshot).resizable().scaledToFill().frame(width: 155, height: 92).clipped().clipShape(RoundedRectangle(cornerRadius: 10))
                    Button("Record idea") { launchScreenshot(screenshot) }
                        .buttonStyle(MosaicButtonStyle(primary: true)).frame(width: 155).accessibilityIdentifier("entryA1Record")
                } else {
                    Button("Simulate screenshot") {
                        let renderer = ImageRenderer(content: BrowsingPrototype().padding(12).frame(width: 350).background(.white))
                        renderer.scale = 2
                        screenshot = renderer.uiImage
                        if screenshot == nil { error = "Screenshot generation failed. Please try again." }
                    }.buttonStyle(MosaicButtonStyle(primary: true)).accessibilityIdentifier("entryA1Screenshot")
                }
            }
        case .a2:
            VStack(alignment: .leading, spacing: 18) {
                if cameraStep {
                    Text("Camera · Demo material").font(.headline)
                    SampleMaterialView().frame(height: 220).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 14))
                    Button("Capture example") {
                        launch(MosaicNote(attachments: [.init(kind: .sample, filename: "")]), .sample)
                    }.buttonStyle(MosaicButtonStyle(primary: true)).accessibilityIdentifier("entryA2Shutter")
                    Button("Use real camera") { launch(MosaicNote(), .camera) }.buttonStyle(MosaicButtonStyle())
                    Button("Back to Home Screen") { cameraStep = false }.frame(minHeight: 44)
                } else {
                    Text("Home Screen").font(.subheadline).foregroundStyle(.secondary)
                    Button { cameraStep = true } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "camera").font(.title).foregroundStyle(MosaicTheme.ink)
                                .frame(width: 56, height: 56).background(.white, in: RoundedRectangle(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Thought Mosaic").font(.subheadline)
                                Text("Camera capture").font(.headline)
                            }
                            Spacer()
                        }.padding(14).frame(minHeight: 108).foregroundStyle(.white)
                            .background(MosaicTheme.action, in: RoundedRectangle(cornerRadius: 18))
                    }.buttonStyle(.plain).accessibilityIdentifier("entryA2Widget")
                    appIcons
                }
            }
        case .b:
            VStack(alignment: .leading, spacing: 18) {
                BackTapSetupInstructions()
                Button("Test opening a record") { launch(MosaicNote(), .direct) }
                    .buttonStyle(MosaicButtonStyle(primary: true))
                    .accessibilityIdentifier("entryBOpen")
                Text("This button tests the record flow. Back Tap requires the system setup above.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        case .c:
            VStack(alignment: .leading, spacing: 18) {
                Text("Home Screen").font(.subheadline).foregroundStyle(.secondary)
                appIcons
                Spacer(minLength: 190)
            }
        }
    }
    private var appIcons: some View {
        HStack(alignment: .top, spacing: 22) {
            Button { launch(MosaicNote(), .direct) } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text("TM").font(.headline.bold()).foregroundStyle(.white).frame(width: 64, height: 64)
                        .background(MosaicTheme.action, in: RoundedRectangle(cornerRadius: 16))
                    Text("Thought Mosaic").font(.system(size: 11)).foregroundStyle(MosaicTheme.ink)
                }.frame(width: 80, alignment: .leading)
            }.buttonStyle(.plain).accessibilityIdentifier("entryCApp")
            ForEach(0..<2) { _ in
                VStack(alignment: .leading, spacing: 5) {
                    RoundedRectangle(cornerRadius: 16).fill(MosaicTheme.material).frame(width: 64, height: 64)
                    Text("Other App").font(.system(size: 11)).foregroundStyle(.secondary)
                }.frame(maxWidth: 80, alignment: .leading)
            }
        }
    }
    private func launchScreenshot(_ image: UIImage) {
        do { launch(MosaicNote(attachments: [try store.importImage(image, kind: .screenshot)]), .direct) }
        catch { self.error = error.localizedDescription }
    }
    private func launch(_ note: MosaicNote, _ entry: CaptureEntry) {
        guard !opened else { return }
        opened = true
        capture(note, entry)
    }
}

private struct BrowsingPrototype: View {
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) { Text("⌕"); Text("Browsing content").font(.subheadline).foregroundStyle(.secondary); Spacer() }
                .padding(10).frame(height: 46).background(MosaicTheme.material, in: RoundedRectangle(cornerRadius: 14))
            RoundedRectangle(cornerRadius: 14).fill(MosaicTheme.material).frame(height: 150)
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 12).fill(Color(white: 216 / 255))
                RoundedRectangle(cornerRadius: 12).fill(Color(white: 227 / 255))
            }.frame(height: 105)
        }
    }
}

/// System Back Tap runs the same App Intent as the other real iOS entry points.
/// Its assignment belongs to Settings; the app must not pretend it can enable it.
struct BackTapSetupInstructions: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Double Back Tap", systemImage: "iphone.rear.camera")
                .font(.headline)
            Text("1. Create a Record idea shortcut")
                .font(.subheadline.bold())
            Text("Open Shortcuts, add an action, search Thought Mosaic and choose Record idea. Save the shortcut.")
                .font(.subheadline)
            ShortcutsLink().accessibilityIdentifier("backTapShortcutsLink")
            Text("2. Assign Double Tap")
                .font(.subheadline.bold())
            Text("Open iPhone Settings → Accessibility → Touch → Back Tap → Double Tap, then select your Record idea shortcut.")
                .font(.subheadline)
            Text("3. Try it in another app")
                .font(.subheadline.bold())
            Text("Unlock the iPhone, open another app, and tap its back twice. Thought Mosaic opens the editor or resumes your draft.")
                .font(.subheadline)
            Text("First-time setup must be completed in Settings. Your Action button keeps its current assignment.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityIdentifier("backTapSetup")
    }
}
