import SwiftUI

struct SavedView: View {
    let note: MosaicNote
    let done: () -> Void
    let again: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("✓").font(.largeTitle.bold()).foregroundStyle(.white)
                    .frame(width: 82, height: 82).background(MosaicTheme.action, in: Circle())
                    .accessibilityHidden(true)
                Text("Saved successfully").font(.title.bold()).accessibilityIdentifier("savedTitle")
                Text("Your record is saved in Thought Mosaic.")
                    .font(.subheadline).foregroundStyle(MosaicTheme.secondary)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Saved content").font(.subheadline.bold())
                    Text(summary).font(.footnote).foregroundStyle(MosaicTheme.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(14)
                    .background(MosaicTheme.subtle, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(MosaicTheme.line))
                Button("Done", action: done).buttonStyle(MosaicButtonStyle(primary: true))
                    .accessibilityIdentifier("finishCapture")
                Button("Keep recording", action: again).buttonStyle(MosaicButtonStyle())
                    .accessibilityIdentifier("captureAgain")
            }.padding(.horizontal, 20).padding(.top, 48).padding(.bottom, 30)
                .frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
    }
    private var summary: String {
        var pieces: [String] = []
        if !note.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { pieces.append("Text") }
        if !note.attachments.isEmpty { pieces.append("\(note.attachments.count)  attachments") }
        if !note.tags.isEmpty { pieces.append("\(note.tags.count)  tags") }
        return pieces.joined(separator: "、") + "Saved on this device."
    }
}
