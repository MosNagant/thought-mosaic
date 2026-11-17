import SwiftUI
import CoreText

enum MosaicTheme {
    static let canvas = Color.white
    static let ink = Color(white: 68 / 255)
    static let action = Color(white: 68 / 255)
    static let secondary = Color(white: 128 / 255)
    static let muted = Color(white: 128 / 255)
    static let line = Color(white: 223 / 255)
    static let material = Color(white: 238 / 255)
    static let placeholder = Color(white: 224 / 255)
    static let subtle = Color(white: 244 / 255)
    static let navigation = Color(white: 228 / 255)
}

enum MosaicFont {
    static func register() {
        guard let data = NSDataAsset(name: "WireframeFont")?.data else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("MosaicNotoSansSC.ttf")
        do { try data.write(to: url, options: .atomic); CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) } catch { }
    }
    static func text(_ size: CGFloat, _ weight: String = "Regular", relativeTo: Font.TextStyle = .body) -> Font {
        .custom("NotoSansSC-Thin_" + weight, size: size, relativeTo: relativeTo)
    }
    static let body = text(17)
    static let label = text(15, "Medium", relativeTo: .subheadline)
    static let page = text(17, "Bold", relativeTo: .headline)
    static let title = text(24, "Bold", relativeTo: .title2)
    static let panel = text(20, "Bold", relativeTo: .title3)
    static let meta = text(13, relativeTo: .caption)
}

enum WorkspaceTab: Hashable { case record, find, boards, profile }

struct WireframeNavigation: View {
    @Binding var selection: WorkspaceTab
    private let tabs: [(WorkspaceTab, String, String)] = [(.record,"Record","HomeIconEdit"),(.find,"Find","BoardsIconSearch"),(.boards,"Boards","FindIconBoard"),(.profile,"Profile","ProfileIconUser")]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(tabs, id: \.0) { tab in
                Button { selection = tab.0 } label: {
                    HStack(spacing: 8) {
                        Image(tab.2)
                        if selection == tab.0 { Text(tab.1).font(MosaicFont.label).lineLimit(1) }
                    }.frame(maxWidth: .infinity, minHeight: 60)
                        .frame(width: selection == tab.0 ? 134 : 64).contentShape(Rectangle())
                        .background(selection == tab.0 ? Color(white: 243 / 255) : .clear, in: Capsule())
                }.buttonStyle(.plain).accessibilityLabel(tab.1).accessibilityIdentifier("tab-" + tab.1.lowercased())
                    .accessibilityAddTraits(selection == tab.0 ? .isSelected : [])
            }
        }.padding(8).background(MosaicTheme.navigation, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 2.5, y: 3)
            .foregroundStyle(MosaicTheme.ink).frame(maxWidth: .infinity).padding(.bottom, 18)
    }
}

struct MosaicButtonStyle: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(primary ? (enabled ? .white : MosaicTheme.secondary) : MosaicTheme.ink)
            .background(primary ? (enabled ? MosaicTheme.action : MosaicTheme.line) : Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(primary ? .clear : MosaicTheme.line, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct TagChip: View {
    let text: String
    var selected = false
    var body: some View {
        Text(text).font(MosaicFont.label).foregroundStyle(MosaicTheme.ink)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(selected ? Color(white: 228 / 255) : MosaicTheme.material, in: RoundedRectangle(cornerRadius: 20))
    }
}

/// Tags wrap naturally on smaller phones and with larger accessibility text.
struct TagFlow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? 350, subviews: subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y),
                                 proposal: .unspecified)
        }
    }
    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        var positions: [CGPoint] = []
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += row + spacing; row = 0 }
            positions.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            row = max(row, size.height)
        }
        return (CGSize(width: width, height: y + row), positions)
    }
}

/// The source Figma uses three gray rounded frames, not an image asset.
struct SampleMaterialView: View {
    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 18).fill(Color(white: 212 / 255))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(MosaicTheme.muted))
                .frame(maxWidth: 68, minHeight: 96, maxHeight: 96)
            RoundedRectangle(cornerRadius: 10).fill(Color(white: 225 / 255))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(MosaicTheme.line))
                .frame(maxWidth: 150, minHeight: 78, maxHeight: 78)
            RoundedRectangle(cornerRadius: 18).fill(Color(white: 204 / 255))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(MosaicTheme.muted))
                .frame(maxWidth: 68, minHeight: 96, maxHeight: 96)
        }
        .frame(maxWidth: .infinity, minHeight: 130)
        .accessibilityLabel("Wireframe image placeholder")
    }
}

struct WireframeChromeHiddenKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}
struct WireframePageHeader: ViewModifier {
    let title: String
    var onClose: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    func body(content: Content) -> some View {
        content.toolbar(.hidden,for:.navigationBar).preference(key:WireframeChromeHiddenKey.self,value:true)
            .safeAreaInset(edge:.top,spacing:0) {
                HStack {
                    if let onClose {
                        Text(title).font(MosaicFont.page)
                        Spacer()
                        Button("Close", action: onClose).font(MosaicFont.label).frame(minWidth:44,minHeight:44).accessibilityIdentifier("closeHomeOverview")
                    } else {
                        Button { dismiss() } label:{ Image("Wf2001612IconBack").frame(width:44,height:44).background(MosaicTheme.material,in:RoundedRectangle(cornerRadius:16)) }.accessibilityLabel("Back")
                        Spacer(); Text(title).font(MosaicFont.page); Spacer();Color.clear.frame(width:44,height:44)
                    }
                }.padding(.horizontal,20).padding(.top,8).padding(.bottom,20).background(.white)
            }
    }
}
extension View { func wireframePage(_ title:String, onClose: (() -> Void)? = nil) -> some View { modifier(WireframePageHeader(title:title,onClose:onClose)) } }
