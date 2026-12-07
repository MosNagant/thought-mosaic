import SwiftUI
import CoreText
import UIKit

enum MosaicTheme {
    static let canvas = Color.white
    static let ink = Color(red:36/255,green:36/255,blue:39/255)
    static let action = Color(red:37/255,green:37/255,blue:38/255)
    static let disabledAction = Color(white:128/255)
    static let dark = Color(red:18/255,green:16/255,blue:17/255)
    static let secondary = Color(red:110/255,green:110/255,blue:116/255)
    static let muted = secondary
    static let line = Color(red:221/255,green:221/255,blue:226/255)
    static let material = Color(white: 240 / 255)
    static let placeholder = Color(white: 224 / 255)
    static let subtle = Color(red:243/255,green:243/255,blue:245/255)
    // Group05 / 完整 / App UI Kit, 963:8390.
    static let navigation = Color(red:48/255,green:48/255,blue:51/255)
    static let navigationInactive = Color(red:97/255,green:98/255,blue:112/255)
    static let purple = Color(red:211/255,green:189/255,blue:251/255)
    static let yellow = Color(red:254/255,green:207/255,blue:2/255)
    static let mint = Color(red:133/255,green:235/255,blue:180/255)
    static let blue = Color(red:55/255,green:141/255,blue:252/255)
    static let coral = Color(red:254/255,green:104/255,blue:103/255)
    static let orange = Color(red:254/255,green:159/255,blue:16/255)
    static let palette: [Color] = [purple,yellow,mint,blue,coral,orange]
    static func tagColor(_ tag: String) -> Color {
        let key=tag.lowercased()
        if key.contains("poster") || key.contains("postcard") || key.contains("figure") || key == "note" { return purple }
        if key.contains("color") || key.contains("drawing") || key.contains("travel") || key == "reading" { return blue }
        if key.contains("show") || key.contains("street") || key.contains("feeling") || key.contains("everyday") { return coral }
        if key.contains("visual") || key.contains("vasual") || key.contains("style") || key.contains("composition") { return mint }
        if key.contains("idea") || key.contains("future") { return yellow }
        if key.contains("paint") || key == "other" { return orange }
        return palette[Int(key.utf8.reduce(UInt64(0)) { ($0 &* 31) &+ UInt64($1) } % UInt64(palette.count))]
    }
    static func tagPalette(_ tag: String) -> (fill: Color, border: Color, selected: [Color]) {
        func color(_ hex: UInt32) -> Color {
            Color(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
        }
        switch tag.lowercased() {
        case "poster", "postcards":
            return (color(0xEADFFC), color(0xBA96ED), [color(0xDCC6FD), color(0xB996F5)])
        case "street observation":
            return (color(0xFDD7D7), color(0xD18086), [color(0xFCB6B6), color(0xFCB6B6)])
        case "drawing reference":
            return (color(0xB7DCFF), color(0x79ACD6), [color(0xB7DCFF), color(0xB7DCFF)])
        case "colors":
            return (color(0xC9E3FF), color(0x6BAAF9), [color(0xC9E3FF), color(0xB7DCFF)])
        case "composition":
            return (color(0xACF6DA), color(0x39D99B), [color(0xACF6DA), mint])
        default:
            let base = tagColor(tag)
            return (base.opacity(0.3), base.opacity(0.8), [base.opacity(0.45), base.opacity(0.7)])
        }
    }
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
    // Compact navigation/section headings retain their native 17 pt role.
    static let page = text(17, "Bold", relativeTo: .headline)
    static let pageTitle = text(28, "Bold", relativeTo: .title)
    static let title = text(24, "Bold", relativeTo: .title2)
    static let panel = text(20, "Bold", relativeTo: .title3)
    static let meta = text(13, relativeTo: .caption)
    static let date = text(12, relativeTo: .caption2)
}

enum MosaicTextRole: Equatable {
    case pageTitle, contentTitle, body, label, meta, date
    var size: CGFloat {
        switch self { case .pageTitle: 28; case .contentTitle: 24; case .body: 17; case .label: 15; case .meta: 13; case .date: 12 }
    }
    var lineHeight: CGFloat { self == .label ? 22 : size * 1.5 }
    var weight: String {
        switch self { case .pageTitle, .contentTitle: "Bold"; case .label: "Medium"; default: "Regular" }
    }
    var relativeTo: Font.TextStyle {
        switch self { case .pageTitle: .title; case .contentTitle: .title2; case .body: .body; case .label: .subheadline; case .meta: .caption; case .date: .caption2 }
    }
}

private struct MosaicTypography: ViewModifier {
    let role: MosaicTextRole
    @ScaledMetric private var pointSize: CGFloat
    @ScaledMetric private var lineHeight: CGFloat
    init(_ role: MosaicTextRole) {
        self.role = role
        _pointSize = ScaledMetric(wrappedValue:role.size,relativeTo:role.relativeTo)
        _lineHeight = ScaledMetric(wrappedValue:role.lineHeight,relativeTo:role.relativeTo)
    }
    func body(content: Content) -> some View {
        let font = UIFont(name:"NotoSansSC-Thin_" + role.weight,size:pointSize) ?? UIFont.systemFont(ofSize:pointSize)
        let extraLeading = max(0,lineHeight - font.lineHeight)
        content.font(MosaicFont.text(role.size,role.weight,relativeTo:role.relativeTo))
            .lineSpacing(extraLeading).padding(.vertical,extraLeading/2)
    }
}

extension View {
    func mosaicTypography(_ role: MosaicTextRole) -> some View { modifier(MosaicTypography(role)) }
}

enum WorkspaceTab: Hashable { case record, find, boards, profile }

struct WireframeNavigation: View {
    @Binding var selection: WorkspaceTab
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let tabs: [(WorkspaceTab, String, String)] = [(.record,"Record","HiFiNavRecord"),(.find,"Find","HiFiNavFind"),(.boards,"Boards","HiFiNavBoards"),(.profile,"Profile","HiFiNavProfile")]
    var body: some View {
        GeometryReader { geometry in
            let width=min(354,geometry.size.width-32)
            let selectedWidth=min(134,width * 0.38)
            HStack(spacing:4) {
                ForEach(tabs,id:\.0) { tab in
                    Button { selection=tab.0 } label: {
                        HStack(spacing:8) {
                            Image(tab.2).renderingMode(.template).resizable().scaledToFit().frame(width:23,height:23).accessibilityHidden(true)
                            if selection == tab.0 { Text(tab.1).font(MosaicFont.label).lineLimit(1).minimumScaleFactor(0.75) }
                        }.frame(width:selection == tab.0 ? selectedWidth : (width-28-selectedWidth)/3,height:60)
                            .contentShape(Rectangle()).foregroundStyle(selection == tab.0 ? .white : MosaicTheme.navigationInactive)
                            .background {
                                if selection == tab.0 {
                                    Capsule().fill(MosaicTheme.navigation)
                                        .overlay(Capsule().strokeBorder(.white.opacity(0.12),lineWidth:1))
                                        .shadow(color:.black.opacity(0.18),radius:10,y:4)
                                }
                            }
                    }.buttonStyle(.plain).accessibilityLabel(tab.1).accessibilityIdentifier("tab-"+tab.1.lowercased())
                        .accessibilityAddTraits(selection == tab.0 ? .isSelected : [])
                }
            }.padding(8)
                .background {
                    if reduceTransparency {
                        Capsule().fill(MosaicTheme.material)
                    } else {
                        // Native backdrop material follows iOS accessibility and avoids blurring tab content.
                        Capsule().fill(.ultraThinMaterial)
                            .overlay(Capsule().fill(.white.opacity(0.32)))
                    }
                }
                .overlay(Capsule().strokeBorder(.white.opacity(0.68),lineWidth:1))
                .shadow(color:.black.opacity(0.24),radius:5,y:5)
                .foregroundStyle(MosaicTheme.ink).frame(maxWidth:.infinity)
        }.frame(height:76).padding(.bottom,18)
    }
}

struct MosaicButtonStyle: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(primary && !enabled ? MosaicFont.text(15,"Bold",relativeTo:.subheadline) : MosaicFont.label)
            .frame(maxWidth: .infinity, minHeight: primary ? 48 : 44)
            .foregroundStyle(primary ? .white : MosaicTheme.ink)
            .background(primary ? (enabled ? MosaicTheme.action : MosaicTheme.disabledAction) : MosaicTheme.canvas)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(primary ? .clear : MosaicTheme.line, lineWidth: 1))
            .opacity(!enabled ? 0.65 : (configuration.isPressed ? 0.8 : 1))
    }
}

struct TagChip: View {
    let text: String
    var selected = false
    var filterStyle = false
    var body: some View {
        let palette = MosaicTheme.tagPalette(text)
        Text(text).font(MosaicFont.label).foregroundStyle(filterStyle && selected ? .white : MosaicTheme.ink)
            .padding(.horizontal,12).padding(.vertical,6)
            .background {
                if filterStyle {
                    Capsule().fill(selected ? MosaicTheme.navigation : MosaicTheme.subtle)
                } else {
                    Capsule().fill(LinearGradient(colors:selected ? palette.selected : [palette.fill,palette.fill],startPoint:.top,endPoint:.bottom))
                        .overlay(Capsule().strokeBorder(palette.border,lineWidth:1))
                }
            }
            .frame(minHeight:44).contentShape(Rectangle())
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
        for (index, frame) in result.frames.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                                 proposal: ProposedViewSize(width: frame.width, height: frame.height))
        }
    }
    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        let availableWidth = max(0, width.isFinite ? width : 350)
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        var frames: [CGRect] = []
        for view in subviews {
            // Constrain each chip before wrapping; placement uses this measured size.
            let measured = view.sizeThatFits(ProposedViewSize(width: availableWidth, height: nil))
            let size = CGSize(width: min(availableWidth, measured.width), height: measured.height)
            if x > 0 && x + size.width > availableWidth { x = 0; y += row + spacing; row = 0 }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            row = max(row, size.height)
        }
        return (CGSize(width: availableWidth, height: y + row), frames)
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
struct MosaicDarkHeaderKey: PreferenceKey {
    // Destination headers override the root page when both are retained by NavigationStack.
    static let defaultValue = 0
    static func reduce(value: inout Int, nextValue: () -> Int) { value = max(value,nextValue()) }
}
struct HighFidelityPageHeader: ViewModifier {
    let title: String
    var subtitle: String? = nil
    var trailingTitle: String? = nil
    var trailingAction: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    func body(content: Content) -> some View {
        content.toolbar(.hidden,for:.navigationBar)
            .preference(key:WireframeChromeHiddenKey.self,value:true)
            .preference(key:MosaicDarkHeaderKey.self,value:3)
            .safeAreaInset(edge:.top,spacing:0) {
                VStack(alignment:.leading,spacing:0) {
                    HStack {
                        Button {dismiss()} label:{Image("HiFiBack").resizable().scaledToFit().frame(width:22,height:22).frame(width:44,height:44)}.accessibilityLabel("Back")
                        Spacer(minLength:0)
                        Text(title).font(MosaicFont.page).lineLimit(1)
                        Spacer(minLength:0)
                        if let trailingTitle,let trailingAction {
                            Button(trailingTitle,action:trailingAction).font(MosaicFont.label).frame(minWidth:44,minHeight:44)
                        } else {Color.clear.frame(width:44,height:44)}
                    }.padding(.horizontal,8)
                    if let subtitle {Text(subtitle).font(MosaicFont.meta).foregroundStyle(.white.opacity(0.8)).padding(.horizontal,20).padding(.bottom,8)}
                }.padding(.top,8).padding(.bottom,8).foregroundStyle(.white)
                    .background(MosaicTheme.dark.ignoresSafeArea(edges:.top))
            }
    }
}
extension View {
    func highFidelityPage(_ title:String, subtitle:String?=nil, trailingTitle:String?=nil, trailingAction:(()->Void)?=nil)->some View {
        modifier(HighFidelityPageHeader(title:title,subtitle:subtitle,trailingTitle:trailingTitle,trailingAction:trailingAction))
    }
}
struct WireframePageHeader: ViewModifier {
    let title: String
    var onClose: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    func body(content: Content) -> some View {
        content.toolbar(.hidden,for:.navigationBar).preference(key:WireframeChromeHiddenKey.self,value:true)
            .preference(key:MosaicDarkHeaderKey.self,value:2)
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
