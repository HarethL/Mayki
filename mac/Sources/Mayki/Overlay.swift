// Copyright (c) 2026 Harith Alammash
import AppKit
import MaykiCore
import SwiftUI

/// A click works at once, without first bringing Mayki to the front.
final class FirstClickView<V: View>: NSHostingView<V> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }

/// A window on top of everything, full-screen meetings too, that never takes the keyboard.
final class Layer: NSPanel {
    init<V: View>(_ view: V, clicks: Bool, hidden: Bool) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let host = FirstClickView(rootView: view); contentView = host
        isOpaque = false; backgroundColor = .clear; hasShadow = false; isReleasedWhenClosed = false; hidesOnDeactivate = false; animationBehavior = .none
        level = .screenSaver; collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        ignoresMouseEvents = !clicks; title = "Mayki"
        if hidden { sharingType = .none }
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    var fitting: NSSize { contentView?.fittingSize ?? .zero }
}

final class Overlay {
    /// From macOS 15 on, screen sharing apps can still see a window that asks to be left out, so the option is offered only before that.
    static var canHide: Bool { if #available(macOS 15, *) { return false }; return true }

    private var layers: [Layer] = [], shown: Shown?
    private let press: () -> Void, options: () -> Void
    init(press: @escaping () -> Void, options: @escaping () -> Void) { self.press = press; self.options = options }

    struct Shown: Equatable { var state: MicState, talking: Bool, canPress: Bool, app: String, settings: Settings, screens: [NSRect] }

    func show(_ s: MicState, talking: Bool, canPress: Bool, app: String, _ o: Settings) {
        let next = Shown(state: s, talking: talking, canPress: canPress, app: app, settings: o, screens: NSScreen.screens.flatMap { [$0.frame, $0.visibleFrame] })
        if next == shown { return }
        shown = next
        let old = layers; layers = []
        let wanted = Look.wanted(s, o.when), hidden = o.hideFromShare && Self.canHide, t = o.text
        if wanted || talking {
            // The first screen is the one with the menu bar.
            for sc in o.allScreens ? NSScreen.screens : Array(NSScreen.screens.prefix(1)) {
                if o.border && wanted { add(Layer(BorderView(color: Color(nsColor: Look.color(s, o.colors)), thickness: o.thickness), clicks: false, hidden: hidden), sc.frame) }
                func badge(_ text: String, _ app: String, _ scale: CGFloat) -> Layer {
                    Layer(BadgeView(state: s, text: text, app: app, colors: o.colors, language: t, canPress: canPress, buttons: o.buttons, scale: scale, press: press, options: options), clicks: o.buttons, hidden: hidden)
                }
                if talking {
                    let l = badge(t[.talking], "", 1.73), z = l.fitting
                    add(l, NSRect(x: sc.frame.midX - z.width / 2, y: sc.frame.maxY - sc.frame.height / 5 - z.height, width: z.width, height: z.height))
                }
                if o.badge && wanted {
                    // The shadow may reach over the gap, so its 16 points are not counted.
                    let l = badge(Look.text(s, t), app, 1), z = l.fitting, v = sc.visibleFrame, gap = (o.border ? o.thickness : 0) + 9 - 16
                    let x = o.position.hasSuffix("left") ? v.minX + gap : o.position.hasSuffix("right") ? v.maxX - z.width - gap : v.midX - z.width / 2
                    add(l, NSRect(x: x, y: o.position.hasPrefix("bottom") ? v.minY + gap : v.maxY - z.height - gap, width: z.width, height: z.height))
                }
            }
        }
        // After the new ones are up, so there is no blink. Later in the loop, because a click may still be running inside an old one.
        DispatchQueue.main.async { for l in old { l.close() } }
    }

    private func add(_ l: Layer, _ r: NSRect) { l.setFrame(r, display: true); l.orderFrontRegardless(); layers.append(l) }
}
