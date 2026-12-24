// Copyright (c) 2026 Harith Alammash
import AppKit
import MaykiCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    let model = Model(), args = CommandLine.arguments
    var item: NSStatusItem!, window: NSWindow?, guide: NSWindow?

    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu(); menu.delegate = self; item.menu = menu
        model.showGuide = { [weak self] in self?.openGuide() }
        model.showOptions = { [weak self] in DispatchQueue.main.async { self?.openOptions() } }
        model.stateChanged = { [weak self] s in
            guard let self else { return }
            self.item.button?.image = Look.tray(s, self.model.settings.colors); self.item.button?.toolTip = Look.text(s, self.model.settings.text)
            self.item.button?.setAccessibilityLabel(Look.text(s, self.model.settings.text))
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in self?.model.render() }
        model.start()
        // Noted before it opens, so it never comes by itself twice.
        if !UserDefaults.standard.bool(forKey: "welcomed") { UserDefaults.standard.set(true, forKey: "welcomed"); model.settings.save(); openGuide() }
        if args.contains("--options") { openOptions() }
        if let i = args.firstIndex(of: "--guide") { openGuide(step: args.dropFirst(i + 1).first.flatMap { Int($0) } ?? 0) }
        if args.contains("--demo") { model.demo() }
        if args.contains("--report") { model.watcher.report { print($0); fflush(stdout) } }
    }

    /// Opening Mayki again brings up its options.
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { openOptions(); return false }
    func applicationWillTerminate(_ n: Notification) { model.stop() }

    func openOptions() {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 720), styleMask: [.titled, .closable, .fullSizeContentView, .resizable], backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden; w.isMovableByWindowBackground = true; w.isReleasedWhenClosed = false; w.delegate = self
            let host = NSHostingController(rootView: OptionsView(m: model)); host.sizingOptions = [.minSize]; w.contentViewController = host
            // Leaves room for the badge at the top, which shows every change.
            let v = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800), h = min(900, v.height - 90)
            w.setContentSize(NSSize(width: 520, height: h)); w.setFrameOrigin(NSPoint(x: v.midX - w.frame.width / 2, y: v.minY + (v.height - 80 - w.frame.height) / 2)); window = w
        }
        window!.title = model.settings.text[.options]
        model.optionsOpen = true; NSApp.activate(ignoringOtherApps: true); window!.makeKeyAndOrderFront(nil)
    }
    func openGuide(step: Int = 0) {
        if guide == nil {
            let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden; w.isMovableByWindowBackground = true; w.isReleasedWhenClosed = false
            let host = NSHostingController(rootView: GuideView(m: model, close: { [weak self] in self?.guide?.close(); self?.guide = nil }, step: step)); host.sizingOptions = []
            w.contentViewController = host; w.setContentSize(GuideView.size); w.center(); guide = w
        }
        guide!.title = model.settings.text[.guide]; NSApp.activate(ignoringOtherApps: true); guide!.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ n: Notification) { model.endRecording(); model.optionsOpen = false; window = nil }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let t = model.settings.text, r = model.now
        menu.userInterfaceLayoutDirection = t.rtl ? .rightToLeft : .leftToRight
        menu.addItem(withTitle: Look.text(r.state, t) + (r.name.isEmpty ? "" : " (\(r.name))"), action: nil, keyEquivalent: "")
        if r.canPress { add(menu, t[r.state == .muted ? .doUnmute : .doMute], #selector(press)) }
        menu.addItem(.separator())
        add(menu, t[.options], #selector(options))
        add(menu, t[.guide], #selector(showGuide))
        add(menu, t[.border], #selector(border), model.settings.border); add(menu, t[.badge], #selector(badge), model.settings.badge)
        menu.addItem(.separator())
        add(menu, t[.quit], #selector(quit))
    }
    func add(_ m: NSMenu, _ title: String, _ a: Selector, _ on: Bool = false) { let i = m.addItem(withTitle: title, action: a, keyEquivalent: ""); i.target = self; i.state = on ? .on : .off }
    @objc func press() { model.pressMic() }
    @objc func showGuide() { openGuide() }
    @objc func options() { openOptions() }
    @objc func border() { model.settings.border.toggle() }
    @objc func badge() { model.settings.badge.toggle() }
    @objc func quit() { NSApp.terminate(nil) }
}

Watcher.trace = CommandLine.arguments.contains("--trace")
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)     // a menu bar program: no Dock icon
// Quitting from a terminal or at log-out also gives the mic back.
let term = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main); signal(SIGTERM, SIG_IGN); term.setEventHandler { NSApp.terminate(nil) }; term.resume()
app.run()
