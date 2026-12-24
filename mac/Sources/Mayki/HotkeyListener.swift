// Copyright (c) 2026 Harith Alammash
import AppKit
import Carbon.HIToolbox
import MaykiCore

/// A shortcut that works in every app. macOS needs no permission for this kind.
final class HotkeyListener {
    private var ref: EventHotKeyRef?, handler: EventHandlerRef?
    private let action: () -> Void

    init(_ action: @escaping () -> Void) {
        self.action = action
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, me in
            Unmanaged<HotkeyListener>.fromOpaque(me!).takeUnretainedValue().action(); return noErr
        }, 1, &kind, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    /// - Returns: false when the Mac refused it, usually because another program has it.
    @discardableResult func set(_ k: Hotkey?) -> Bool {
        if let r = ref { UnregisterEventHotKey(r); ref = nil }
        guard let k else { return true }
        var m = 0
        if k.mods.contains(.ctrl) { m |= controlKey }; if k.mods.contains(.alt) { m |= optionKey }; if k.mods.contains(.shift) { m |= shiftKey }; if k.mods.contains(.cmd) { m |= cmdKey }
        return RegisterEventHotKey(UInt32(k.key), UInt32(m), EventHotKeyID(signature: 0x4D61796B, id: 1), GetApplicationEventTarget(), 0, &ref) == noErr
    }
}

extension Hotkey {
    init(_ e: NSEvent) {
        var m: Mods = []
        if e.modifierFlags.contains(.control) { m.insert(.ctrl) }; if e.modifierFlags.contains(.option) { m.insert(.alt) }
        if e.modifierFlags.contains(.shift) { m.insert(.shift) }; if e.modifierFlags.contains(.command) { m.insert(.cmd) }
        self.init(mods: m, key: Int(e.keyCode))
    }
}
