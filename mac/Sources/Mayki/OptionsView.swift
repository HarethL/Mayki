// Copyright (c) 2026 Harith Alammash
import AppKit
import MaykiCore
import SwiftUI

/// The options page. Every change applies and saves at once, so there is no OK button.
struct OptionsView: View {
    @ObservedObject var m: Model
    var t: Texts { m.settings.text }

    var body: some View {
        Form {
            Section {
                Toggle(t[.border], isOn: $m.settings.border)
                LabeledContent(t[.thickness]) { HStack { Slider(value: Binding(get: { m.settings.thickness }, set: { m.settings.thickness = $0.rounded() }), in: Settings.thicknessRange).labelsHidden().frame(width: 180); Text("\(Int(m.settings.thickness))").monospacedDigit().frame(width: 24) } }.disabled(!m.settings.border)
            }
            Section {
                Toggle(t[.badge], isOn: $m.settings.badge)
                Group {
                    Picker(t[.position], selection: $m.settings.position) { ForEach(Settings.positions, id: \.0) { Text(t[$0.1]).tag($0.0) } }
                    Toggle(t[.buttons], isOn: $m.settings.buttons)
                }.disabled(!m.settings.badge)
            }
            Section {
                Picker(t[.colors], selection: $m.settings.colors) { Text(t[.colorsNormal]).tag(0); Text(t[.colorsSwapped]).tag(1); Text(t[.colorBlind]).tag(2) }
                Picker(t[.when], selection: $m.settings.when) { Text(t[.whenAlways]).tag(0); Text(t[.whenOpen]).tag(1); Text(t[.whenMuted]).tag(2) }
            }
            Section {
                Toggle(t[.shortcut], isOn: $m.settings.shortcut)
                VStack(alignment: .leading, spacing: 6) {
                    Button { m.recording ? m.endRecording() : m.beginRecording() } label: { Text(m.recording ? "…" : m.settings.keys.symbols).font(.body.monospaced()).frame(maxWidth: .infinity) }
                        .controlSize(.large).disabled(!m.settings.shortcut)
                    note(m.shortcutTaken ? t[.shortcutTaken] : t[.shortcutHint], m.shortcutTaken)
                }
            }
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(t[.access], isOn: $m.readButtons)
                    note(t[.accessHint])
                    if m.settings.readButtons && !m.accessAllowed { Button(t[.openPermission]) { m.openPermission("Privacy_Accessibility") } }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(t[.talkingAlert], isOn: $m.talkAlert).disabled(!m.settings.readButtons)
                    note(t[.talkHint])
                    if m.settings.talkAlert && m.micDenied { Button(t[.openPermission]) { m.openPermission("Privacy_Microphone") } }
                }
            }
            Section {
                Toggle(t[.allScreens], isOn: $m.settings.allScreens)
                if Overlay.canHide { Toggle(t[.hide], isOn: $m.settings.hideFromShare) }
                // The English word stays beside the translated one, so nobody gets stuck in a language they can't read.
                Picker(t.code == "en" ? t[.language] : t[.language] + " (Language)", selection: $m.settings.language) { Text(t[.auto]).tag("auto"); ForEach(Texts.all, id: \.code) { Text($0.name).tag($0.code) } }
                Toggle(t[.startup], isOn: $m.atLogin)
            }
            if !m.knownApps.isEmpty {
                Section(t[.ignore]) { ForEach(m.knownApps, id: \.self) { id in Toggle(m.name(id), isOn: Binding(get: { m.settings.ignored.contains(id) }, set: { if $0 { m.settings.ignored.insert(id) } else { m.settings.ignored.remove(id) } })) } }
            }
            Section {
                HStack { Button(t[.guide]) { m.showGuide() }; Button(t[.demo]) { m.demo() }; Button(t[.report]) { m.saveReport() }; Spacer(); Button(t[.quit]) { NSApp.terminate(nil) } }
            } footer: { Text(m.credit).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity) }
        }
        .formStyle(.grouped).toggleStyle(.switch).tint(Look.accent)
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 10) { Image(nsImage: Look.logo(32)).accessibilityHidden(true); Text(t[.options]).font(.system(size: 18, weight: .semibold)); Spacer() }
                .padding(.horizontal, 24).padding(.top, 34).padding(.bottom, 4)
        }
        .background { Blur(material: .hudWindow).ignoresSafeArea() }
        .environment(\.layoutDirection, t.rtl ? .rightToLeft : .leftToRight)
        .environment(\.locale, Locale(identifier: t.code))
        .frame(width: 520)
        .ignoresSafeArea(edges: .top)
    }

    func note(_ s: String, _ warn: Bool = false) -> some View { Text(s).font(.callout).foregroundStyle(warn ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.secondary)).fixedSize(horizontal: false, vertical: true) }
}
