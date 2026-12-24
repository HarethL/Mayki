// Copyright (c) 2026 Harith Alammash
import AppKit
import MaykiCore
import SwiftUI

extension NSColor { convenience init(hex: Int) { self.init(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1) } }

enum Look {
    static let accent = Color(nsColor: NSColor(hex: 0x7c4ddb)), lilac = NSColor(hex: 0xc9b6ff), aubergine = NSColor(hex: 0x2a1240)

    static func color(_ s: MicState, _ colors: Int) -> NSColor {
        switch s {
        case .open: return NSColor(hex: [0x16a34a, 0xdc2626, 0x0072b2][colors])
        case .muted: return NSColor(hex: [0xdc2626, 0x16a34a, 0xd55e00][colors])
        case .unknown where colors != 2: return NSColor(hex: 0xc26a05)
        default: return NSColor(hex: 0x64748b)
        }
    }
    static func text(_ s: MicState, _ t: Texts) -> String { t[s == .open ? .open : s == .muted ? .muted : s == .unknown ? .unknown : .idle] }

    /// A mic that may be open is shown under "only when open" too.
    static func wanted(_ s: MicState, _ when: Int) -> Bool { s != .idle && (when == 0 || when == 1 && s != .muted || when == 2 && s == .muted) }

    /// The Mayki face on its 64-unit grid. Eyes open: the mic is open. Closed: muted. One closed: unclear.
    /// Small sizes get bigger eyes and thicker lines.
    static func face(_ g: CGContext, _ r: CGRect, _ face: NSColor, _ behind: NSColor, _ s: MicState, small: Bool, fine: Bool = false) {
        g.saveGState(); g.translateBy(x: r.minX, y: r.minY); g.scaleBy(x: r.width / 64, y: r.height / 64)
        g.setLineCap(.round); g.setFillColor(face.cgColor); g.setStrokeColor(face.cgColor); g.setLineWidth(fine ? 5 : small ? 7 : 5.5)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        g.addPath(small ? CGPath(roundedRect: CGRect(x: 13, y: 0, width: 38, height: 44), cornerWidth: 19, cornerHeight: 19, transform: nil)
                        : CGPath(roundedRect: CGRect(x: 15, y: 3, width: 34, height: 42), cornerWidth: 17, cornerHeight: 17, transform: nil)); g.fillPath()
        if small { g.move(to: p(4, 32)); g.addCurve(to: p(32, 55), control1: p(4, 46), control2: p(15, 55)); g.addCurve(to: p(60, 32), control1: p(49, 55), control2: p(60, 46)); g.move(to: p(32, 55)); g.addLine(to: p(32, 64)) }
        else { g.move(to: p(7, 31)); g.addCurve(to: p(32, 52.5), control1: p(7, 44), control2: p(17, 52.5)); g.addCurve(to: p(57, 31), control1: p(47, 52.5), control2: p(57, 44)); g.move(to: p(32, 53)); g.addLine(to: p(32, 61)) }
        g.strokePath()
        g.setFillColor(behind.cgColor); g.setStrokeColor(behind.cgColor); g.setLineWidth(fine ? 5 : small ? 6 : 3.8)
        for (x, open) in [(small ? 24 : 24.6, s == .open || s == .unknown), (small ? 40 : 39.4, s == .open)] as [(CGFloat, Bool)] {
            if open { g.fillEllipse(in: small ? CGRect(x: x - 5, y: 15.5, width: 10, height: 15) : CGRect(x: x - 4.2, y: 18, width: 8.4, height: 12)) }
            else if small { g.move(to: p(x - 4.5, 25)); g.addLine(to: p(x + 4.5, 25)); g.strokePath() }
            else { g.move(to: p(x - 4.6, 24)); g.addCurve(to: p(x + 4.6, 24), control1: p(x - 1.53, 27.33), control2: p(x + 1.53, 27.33)); g.strokePath() }
        }
        g.restoreGState()
    }

    static func image(_ size: CGFloat, _ draw: @escaping (CGContext, CGRect) -> Void) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: true) { r in if let g = NSGraphicsContext.current?.cgContext { draw(g, r) }; return true }
    }

    /// The face in a circle of the state's colour, as on the badge.
    static func chip(_ s: MicState, _ colors: Int, _ size: CGFloat) -> NSImage {
        let c = color(s, colors)
        return image(size) { g, r in g.setFillColor(c.cgColor); g.fillEllipse(in: r); face(g, r.insetBy(dx: size * 0.1875, dy: size * 0.1875), .white, c, s, small: true, fine: true) }
    }

    /// The picture in the menu bar.
    static func tray(_ s: MicState, _ colors: Int) -> NSImage {
        let c = color(s, colors)
        let i = image(18) { g, r in
            g.setFillColor(c.cgColor); g.addPath(CGPath(roundedRect: r, cornerWidth: 4.5, cornerHeight: 4.5, transform: nil)); g.fillPath()
            face(g, r.insetBy(dx: 1.5, dy: 1.5), .white, c, s, small: true)
        }
        i.isTemplate = false; return i
    }

    /// The Mayki logo, never in a state colour.
    static func logo(_ size: CGFloat) -> NSImage {
        image(size) { g, r in
            g.setFillColor(lilac.cgColor); g.addPath(CGPath(roundedRect: r, cornerWidth: size * 0.27, cornerHeight: size * 0.27, transform: nil)); g.fillPath()
            face(g, r.insetBy(dx: size * 0.17, dy: size * 0.17), aubergine, .white, .open, small: size <= 32)
        }
    }
}

/// Glass drawn by macOS itself, so Mayki never looks at the screen and needs no Screen Recording permission.
struct GlassCapsule: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26, *) { content.glassEffect(.regular, in: Capsule()) }
        else { content.background { Blur().clipShape(Capsule()) }.overlay { Capsule().strokeBorder(.white.opacity(0.28), lineWidth: 1) }.shadow(color: .black.opacity(0.22), radius: 7, y: 3) }
    }
}

struct Blur: NSViewRepresentable {
    var material = NSVisualEffectView.Material.popover
    func makeNSView(context: Context) -> NSVisualEffectView { let v = NSVisualEffectView(); v.material = material; v.blendingMode = .behindWindow; v.state = .active; return v }
    func updateNSView(_ v: NSVisualEffectView, context: Context) { v.material = material }
}

/// The badge: the face, a text, the app and up to two buttons. scale 1.73 is the "talking while muted" banner.
struct BadgeView: View {
    let state: MicState, text: String, app: String, colors: Int, language: Texts, canPress: Bool, buttons: Bool, scale: CGFloat
    let press: () -> Void, options: () -> Void

    var body: some View {
        HStack(spacing: 6 * scale) {
            Image(nsImage: Look.chip(state, colors, 32 * scale)).accessibilityHidden(true)
            Text(text).font(.system(size: 14.5 * scale, weight: .medium)).foregroundStyle(.primary)
            if !app.isEmpty { Text(app).font(.system(size: 14.5 * scale)).foregroundStyle(.secondary) }
            if buttons && canPress { PillButton(scale: scale, action: press) { Text(language[state == .muted ? .doUnmute : .doMute]).font(.system(size: 14.5 * scale, weight: .medium)).padding(.horizontal, 11 * scale) } }
            if buttons { PillButton(scale: scale, plain: true, action: options) { Image(systemName: "slider.horizontal.3").font(.system(size: 14 * scale, weight: .medium)).frame(width: 32 * scale) }.accessibilityLabel(language[.options]) }
        }
        .lineLimit(1).fixedSize()
        .padding(6 * scale).padding(.trailing, buttons ? 0 : 8 * scale)
        .modifier(GlassCapsule())
        .environment(\.layoutDirection, language.rtl ? .rightToLeft : .leftToRight)
        .padding(16)        // room for the shadow
    }
}

struct PillButton<Label: View>: View {
    let scale: CGFloat; var plain = false; let action: () -> Void
    @ViewBuilder let label: Label
    @State private var over = false
    var body: some View {
        Button(action: action) { label.frame(height: 32 * scale).background(Capsule().fill(.primary.opacity((plain ? 0 : 0.11) + (over ? 0.12 : 0)))).contentShape(Capsule()) }
            .buttonStyle(.plain).onHover { over = $0 }
    }
}

struct BorderView: View {
    let color: Color, thickness: CGFloat
    var body: some View {
        ZStack {
            Rectangle().strokeBorder(color.opacity(0.35), lineWidth: thickness * 2.2).blur(radius: thickness * 0.9)
            Rectangle().strokeBorder(color, lineWidth: thickness)
        }.clipped().ignoresSafeArea()
    }
}
