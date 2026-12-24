// Copyright (c) 2026 Harith Alammash
import AppKit
import MaykiCore
import SwiftUI

/// The short guide that opens once after installing, and later from the options page and the menu.
struct GuideView: View {
    @ObservedObject var m: Model
    let close: () -> Void
    @State var step = 0
    static let steps = 5, size = NSSize(width: 500, height: 500)
    var t: Texts { m.settings.text }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) { Image(nsImage: Look.logo(32)).accessibilityHidden(true); Text(t[.guide]).font(.system(size: 18, weight: .semibold)); Spacer() }.padding(.bottom, 18)
            Group {
                switch step {
                case 0: colors
                case 1: page(t[.guideMute], [t[.guideMuteText], t[.guideKeysText].replacingOccurrences(of: "{0}", with: "\u{2068}\(m.settings.keys.symbols)\u{2069}")]) { sample(.open, Look.text(.open, t), 1) }
                case 2: page(t[.guideTalk], [t[.guideTalkText], t[.guideTalkMac]]) { sample(.muted, t[.talking], 1.15) }
                case 3: page(t[.guideFree], [t[.guideFreeText]]) { sample(.unknown, Look.text(.unknown, t), 1) } extra: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(t[.guideAccess]).font(.headline); Text(t[.guideAccessText]).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        if m.settings.readButtons && m.accessAllowed { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                        else { Button(t[.openPermission]) { m.readButtons = true; m.openPermission("Privacy_Accessibility") } }
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(RoundedRectangle(cornerRadius: 14).fill(.primary.opacity(0.06)))
                }
                default: page(t[.guideOptions], [t[.guideOptionsText]]) { Image(nsImage: Look.tray(.idle, m.settings.colors)).resizable().frame(width: 44, height: 44) }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            HStack {
                if step == 0 { Button(t[.skip], action: close) } else { Button(t[.back]) { step -= 1 } }
                Spacer()
                HStack(spacing: 6) { ForEach(0..<Self.steps, id: \.self) { Circle().fill($0 == step ? AnyShapeStyle(Look.accent) : AnyShapeStyle(.tertiary)).frame(width: 7, height: 7) } }.accessibilityHidden(true)
                Spacer()
                Button(step == Self.steps - 1 ? t[.start] : t[.next]) { if step == Self.steps - 1 { close() } else { step += 1 } }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }.controlSize(.large).padding(.top, 14)
        }
        .padding(.horizontal, 26).padding(.top, 34).padding(.bottom, 22)
        .frame(width: GuideView.size.width, height: GuideView.size.height)
        .tint(Look.accent)
        .background { Blur(material: .hudWindow).ignoresSafeArea() }
        .background { Button("", action: close).keyboardShortcut(.cancelAction).hidden() }
        .environment(\.layoutDirection, t.rtl ? .rightToLeft : .leftToRight)
        .environment(\.locale, Locale(identifier: t.code))
        .ignoresSafeArea(edges: .top)
    }

    var colors: some View {
        page(t[.guideHello], [t[.guideColors]]) {
            HStack(alignment: .top, spacing: 8) {
                ForEach([MicState.open, .muted, .unknown], id: \.rawValue) { s in
                    VStack(spacing: 10) { Image(nsImage: Look.chip(s, m.settings.colors, 60)).accessibilityHidden(true); Text(Look.text(s, t)).multilineTextAlignment(.center) }.frame(maxWidth: .infinity)
                }
            }.padding(.vertical, 10)
        }
    }

    func sample(_ s: MicState, _ text: String, _ scale: CGFloat) -> some View {
        BadgeView(state: s, text: text, app: "", colors: m.settings.colors, language: t, canPress: true, buttons: true, scale: scale, press: {}, options: {}).allowsHitTesting(false).accessibilityHidden(true)
    }

    func page<P: View>(_ title: String, _ lines: [String], @ViewBuilder picture: () -> P) -> some View { page(title, lines, picture: picture, extra: { EmptyView() }) }
    func page<P: View, X: View>(_ title: String, _ lines: [String], @ViewBuilder picture: () -> P, @ViewBuilder extra: () -> X) -> some View {
        VStack(spacing: 12) {
            picture().frame(maxWidth: .infinity, minHeight: 96).padding(10).background(RoundedRectangle(cornerRadius: 18).fill(.primary.opacity(0.06)))
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.title3.weight(.semibold))
                ForEach(lines, id: \.self) { Text($0).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            extra()
        }
    }
}
