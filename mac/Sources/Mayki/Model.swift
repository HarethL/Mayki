// Copyright (c) 2026 Harith Alammash
import AppKit
import AVFoundation
import Combine
import MaykiCore

/// The state of the program: what the mic does, what the person chose, and what to draw from it.
final class Model: ObservableObject {
    static let demoSteps: [MicState] = [.open, .muted, .muted, .unknown], demoTalking = 2

    @Published var settings = Settings.load() { didSet { if settings != oldValue { settings.save(); apply() } } }
    @Published var now = Reading()
    @Published var recording = false
    @Published var shortcutTaken = false
    @Published var accessAllowed = ButtonReader.allowed
    @Published var micDenied = false
    @Published var optionsOpen = false { didSet { render() } }

    var showOptions: () -> Void = {}, showGuide: () -> Void = {}, stateChanged: (MicState) -> Void = { _ in }
    private var demoStep = -1, demoTimer: Timer?, slow: Timer?, keyMonitor: Any?
    private lazy var overlay = Overlay(press: { [weak self] in self?.pressMic() }, options: { [weak self] in self?.showOptions() })
    private lazy var hotkey = HotkeyListener { [weak self] in self?.pressMic() }
    private(set) lazy var watcher = Watcher { [weak self] r in self?.now = r; self?.render() }

    func start() {
        apply(); watcher.start()
        // The person gives permissions in System Settings, which tells nobody.
        slow = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self else { return }
            let a = ButtonReader.allowed; if a != self.accessAllowed { self.accessAllowed = a }
            let s = AVCaptureDevice.authorizationStatus(for: .audio), d = s == .denied || s == .restricted; if d != self.micDenied { self.micDenied = d }
        }
    }
    func stop() { hotkey.set(nil); watcher.stop() }

    private func apply() {
        watcher.options = .init(ignored: settings.ignored, readButtons: settings.readButtons, talkAlert: settings.talkAlert)
        if !recording { listen() }
        render()
    }
    private func listen() { let taken = !hotkey.set(settings.shortcut ? settings.keys : nil); if taken != shortcutTaken { shortcutTaken = taken } }

    func render() {
        // While the options are open and no app uses the mic, show a sample so every change is visible at once.
        let demo = demoStep >= 0, sample = !demo && optionsOpen && now.state == .idle, t = settings.text
        let s = demo ? Self.demoSteps[demoStep] : sample ? (settings.when == 2 ? .muted : .open) : now.state
        overlay.show(s, talking: demo ? demoStep == Self.demoTalking && settings.talkAlert : !sample && now.talking, canPress: demo || sample || now.canPress, app: demo || sample ? t[.demoTag] : now.name, settings)
        stateChanged(sample ? .idle : s)
    }

    func demo() {
        demoTimer?.invalidate(); demoStep = 0; render()
        demoTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] tm in
            guard let self else { return tm.invalidate() }
            self.demoStep += 1; if self.demoStep >= Self.demoSteps.count { self.demoStep = -1; tm.invalidate() }
            self.render()
        }
    }

    /// The badge button and the shortcut. During a preview there is nothing to press.
    func pressMic() { if demoStep < 0 && now.canPress { watcher.press(now.state) } }

    var atLogin: Bool { get { Settings.atLogin } set { Settings.atLogin = newValue; objectWillChange.send() } }

    var readButtons: Bool {
        get { settings.readButtons }
        set { settings.readButtons = newValue; if newValue && !ButtonReader.allowed { _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) } }
    }
    var talkAlert: Bool {
        get { settings.talkAlert }
        set { settings.talkAlert = newValue; if newValue { AVCaptureDevice.requestAccess(for: .audio) { ok in DispatchQueue.main.async { self.micDenied = !ok } } } }
    }
    func openPermission(_ pane: String) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane)!) }

    var knownApps: [String] { Set(now.apps).union(settings.ignored).sorted() }
    func name(_ id: String) -> String { watcher.displayName(id) }
    var credit: String { "Mayki \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")   © 2026 Harith Alammash" }

    /// Off while the box waits for keys, so the current combination can be typed into it.
    func beginRecording() {
        recording = true; hotkey.set(nil)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self else { return e }
            let k = Hotkey(e)
            if k.allowed { self.endRecording(); self.settings.keys = k; self.listen() } else if e.keyCode == 53 { self.endRecording() }
            return nil
        }
    }
    func endRecording() { if let k = keyMonitor { NSEvent.removeMonitor(k); keyMonitor = nil }; if recording { recording = false; listen() } }

    func saveReport() {
        watcher.report { text in
            let f = FileManager.default.temporaryDirectory.appendingPathComponent("Mayki-report.txt")
            do { try text.write(to: f, atomically: true, encoding: .utf8); NSWorkspace.shared.open(f) } catch { NSAlert(error: error).runModal() }
        }
    }
}
