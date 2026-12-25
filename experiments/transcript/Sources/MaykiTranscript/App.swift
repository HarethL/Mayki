// Copyright (c) 2026 Harith Alammash
import AppKit
import SwiftUI
import Translation
import UniformTypeIdentifiers

@main struct TranscriptApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    var body: some Scene {
        Window(L("تفريغ مايكي", "Mayki Transcript"), id: "main") { MainView(model: delegate.model) }
            .defaultSize(width: 460, height: 520)
            .commands {
                CommandGroup(replacing: .newItem) {}
                CommandGroup(replacing: .saveItem) { Button(L("حفظ…", "Save…")) { delegate.model.save() }.keyboardShortcut("s").disabled(delegate.model.lines.isEmpty) }
            }
    }
}

final class Delegate: NSObject, NSApplicationDelegate {
    @MainActor let model = Model()
    func applicationDidFinishLaunching(_ n: Notification) {
        let a = CommandLine.arguments
        if a.contains("--translate") { model.translate = true }
        if let i = a.firstIndex(of: "--file"), a.count > i + 1 { model.open(URL(fileURLWithPath: a[i + 1])) }
        if a.contains("--listen") { model.toggle() }
        if let i = a.firstIndex(of: "--stop-after"), a.count > i + 1, let s = Double(a[i + 1]) { DispatchQueue.main.asyncAfter(deadline: .now() + s) { self.model.stop() } }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if model.saved || tracing { return .terminateNow }
        let q = NSAlert(); q.messageText = L("النص لم يُحفظ", "The text is not saved"); q.informativeText = L("إذا أغلقت الآن يُحذف النص.", "If you quit now, the text is gone.")
        q.addButton(withTitle: L("حفظ…", "Save…")); q.addButton(withTitle: L("إغلاق بدون حفظ", "Quit without saving")); q.addButton(withTitle: L("رجوع", "Cancel"))
        switch q.runModal() {
        case .alertFirstButtonReturn: return model.save() ? .terminateNow : .terminateCancel
        case .alertSecondButtonReturn: return .terminateNow
        default: return .terminateCancel
        }
    }
}

struct MainView: View {
    @ObservedObject var model: Model
    @State private var picking = false
    private var speechRTL: Bool { model.source.characterDirection == .rightToLeft }

    var body: some View {
        VStack(spacing: 0) {
            words
            Divider()
            controls.padding(12)
        }
        .frame(minWidth: 380, minHeight: 320)
        .environment(\.layoutDirection, arabicUI ? .rightToLeft : .leftToRight)
        .task { await model.loadLanguages() }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.audio, .movie]) { r in if case .success(let u) = r { model.open(u) } }
        .dropDestination(for: URL.self) { urls, _ in guard let u = urls.first, !model.busy else { return false }; model.open(u); return true }
        .background { if model.translate { Translator(model: model).id(model.speech) } }
    }

    private var words: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if model.lines.isEmpty && model.partial.isEmpty {
                        Text(L("اضغط «ابدأ» وتكلّم، أو اسحب ملفًا صوتيًا إلى هنا.\nالتفريغ يتم على جهازك، ولا يُحفظ الصوت.",
                               "Press Start and talk, or drop an audio file here.\nTranscription happens on this Mac. Audio is not saved."))
                            .foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(model.lines) { l in
                        VStack(alignment: .leading, spacing: 3) {
                            line(l.text, speechRTL)
                            if model.translate, let t = l.translated { line(t, !speechRTL).foregroundStyle(.secondary) }
                        }
                    }
                    if !model.partial.isEmpty { line(model.partial, speechRTL).foregroundStyle(.tertiary) }
                    Color.clear.frame(height: 1).id("end")
                }.padding(16)
            }
            .onChange(of: model.lines.count) { scroll.scrollTo("end") }
            .onChange(of: model.partial) { scroll.scrollTo("end") }
        }
    }
    private func line(_ t: String, _ rtl: Bool) -> some View {
        Text(t).font(.system(size: 15)).lineSpacing(4).textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading).environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let p = model.problem { Text(p).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                Button(action: main) { Label(mainTitle, systemImage: model.state == .listening ? "stop.fill" : "mic.fill").frame(minWidth: 90) }
                    .buttonStyle(.borderedProminent).tint(model.state == .listening ? .red : .accentColor).controlSize(.large)
                    .disabled(model.state == .finishing).keyboardShortcut("r")
                if model.state == .preparing || model.state == .reading || model.state == .finishing { ProgressView().controlSize(.small) }
                Spacer()
                Button { picking = true } label: { Image(systemName: "waveform.badge.plus") }.help(L("افتح ملفًا صوتيًا", "Open an audio file")).disabled(model.busy)
                Button { model.copy() } label: { Image(systemName: "doc.on.doc") }.help(L("انسخ النص", "Copy the text")).disabled(model.lines.isEmpty)
                Button { model.save() } label: { Image(systemName: "square.and.arrow.down") }.help(L("احفظ النص", "Save the text")).disabled(model.lines.isEmpty)
                Button { model.clear() } label: { Image(systemName: "trash") }.help(L("امسح النص", "Clear the text")).disabled(model.lines.isEmpty || model.busy)
            }
            HStack {
                Picker(L("لغة الكلام", "Spoken language"), selection: $model.speech) {
                    ForEach(model.languages, id: \.identifier) { Text(model.name($0)).tag($0.identifier(.bcp47)) }
                }.fixedSize().disabled(model.busy || model.languages.isEmpty)
                Spacer()
                Toggle(model.speech.hasPrefix("ar") ? L("ترجمة للإنجليزية", "Translate to English") : L("ترجمة للعربية", "Translate to Arabic"), isOn: $model.translate).toggleStyle(.switch).controlSize(.small)
            }
        }
    }
    private var mainTitle: String {
        switch model.state {
        case .idle: L("ابدأ", "Start")
        case .preparing: L("إلغاء التجهيز", "Cancel")
        case .reading: L("إلغاء", "Cancel")
        case .listening, .finishing: L("إيقاف", "Stop")
        }
    }
    private func main() { model.state == .preparing || model.state == .reading ? model.cancelReading() : model.toggle() }
}

/// Uses the translation built into macOS. macOS itself asks before it fetches a language.
struct Translator: View {
    @ObservedObject var model: Model
    var body: some View {
        Color.clear.translationTask(source: model.source, target: model.target) { session in
            do {
                try await session.prepareTranslation(); trace("translation ready")
                while !Task.isCancelled {
                    let next = await MainActor.run { model.lines.first { $0.translated == nil } }
                    guard let next else { try await Task.sleep(for: .milliseconds(200)); continue }
                    let r = try await session.translate(next.text)
                    await MainActor.run { model.setTranslation(next.id, r.targetText) }
                }
            } catch is CancellationError {} catch {
                trace("translation error \(error)")
                await MainActor.run { model.problem = L("الترجمة غير جاهزة: ", "Translation is not ready: ") + error.localizedDescription; model.translate = false }
            }
        }
    }
}
