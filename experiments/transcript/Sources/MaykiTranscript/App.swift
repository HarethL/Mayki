// Copyright (c) 2026 Harith Alammash
import AppKit
import SwiftUI
import Translation
import UniformTypeIdentifiers
import Words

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
        if a.contains("--better") { model.getBetter() }
        if let f = a.first(where: { $0.hasPrefix("--file=") }) { model.open(URL(fileURLWithPath: String(f.dropFirst(7)))) }
        if a.contains("--listen") { model.toggle() }
        if let i = a.firstIndex(of: "--stop-after"), a.count > i + 1, let s = Double(a[i + 1]) { DispatchQueue.main.asyncAfter(deadline: .now() + s) { self.model.stop() } }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Model.takeInTyping()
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
    @State private var remembering = false
    private var speechRTL: Bool { model.source.characterDirection == .rightToLeft }

    var body: some View {
        VStack(spacing: 0) {
            words
            if model.better != .ready { betterBar }
            Divider()
            controls.padding(12)
        }
        .frame(minWidth: 440, minHeight: 320)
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
                    if model.lines.isEmpty && model.partial.isEmpty && model.waiting.isEmpty {
                        Text(L("اضغط «ابدأ» وتكلّم، أو اسحب ملفًا صوتيًا إلى هنا.\nالتفريغ يتم على جهازك، ولا يُحفظ الصوت.\n\nإذا كُتب اسم خطأ، اضغط عليه وصححه، وسيكتبه التطبيق صحيحًا بعدها.",
                               "Press Start and talk, or drop an audio file here.\nTranscription happens on this Mac. Audio is not saved.\n\nIf a name comes out wrong, click it and correct it. The app gets it right from then on."))
                            .foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(model.lines) { l in
                        VStack(alignment: .leading, spacing: 3) {
                            EditableLine(text: l.text, rtl: speechRTL) { model.correct(l.id, $0) }.id("\(l.id) \(l.text)")
                            if model.translate, let t = l.translated { line(t, !speechRTL).foregroundStyle(.secondary) }
                        }
                    }
                    ForEach(Array(model.waiting.enumerated()), id: \.offset) { _, w in if !w.isEmpty { line(w, speechRTL).foregroundStyle(.tertiary) } }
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
            if let r = model.justLearned {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle").foregroundStyle(.green)
                    Text(r.active ? L("سأكتبها «\(r.right)» من الآن", "From now on: “\(r.right)”")
                                  : L("إذا صححتها مرة ثانية، سأكتبها «\(r.right)» دائمًا", "Correct it once more and it stays “\(r.right)”")).lineLimit(1)
                    Button(L("تراجع", "Undo")) { model.forget(r) }.buttonStyle(.link)
                    Spacer()
                }.font(.callout)
            }
            if let p = model.problem { Text(p).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                Button(action: main) { Label(mainTitle, systemImage: model.state == .listening ? "stop.fill" : "mic.fill").frame(minWidth: 90) }
                    .buttonStyle(.borderedProminent).tint(model.state == .listening ? .red : .accentColor).controlSize(.large)
                    .disabled(model.state == .finishing).keyboardShortcut("r")
                if model.state == .preparing || model.state == .reading || model.state == .finishing { ProgressView().controlSize(.small) }
                Spacer()
                Button { remembering = true } label: { Image(systemName: "character.book.closed") }.help(L("ما تعلّمه", "What it has learned"))
                    .popover(isPresented: $remembering, arrowEdge: .top) { remembered }
                Button { picking = true } label: { Image(systemName: "waveform.badge.plus") }.help(L("افتح ملفًا صوتيًا", "Open an audio file")).disabled(model.busy)
                Button { model.copy() } label: { Image(systemName: "doc.on.doc") }.help(L("انسخ النص", "Copy the text")).disabled(model.lines.isEmpty)
                Button { model.save() } label: { Image(systemName: "square.and.arrow.down") }.help(L("احفظ النص", "Save the text")).disabled(model.lines.isEmpty)
                Button { model.clear() } label: { Image(systemName: "trash") }.help(L("امسح النص", "Clear the text")).disabled(model.lines.isEmpty || model.busy)
            }
            HStack {
                Picker(L("لغة الكلام", "Spoken language"), selection: $model.speech) {
                    ForEach(model.languages, id: \.identifier) { Text(model.name($0)).tag($0.identifier(.bcp47)) }
                }.frame(maxWidth: 270).disabled(model.busy || model.languages.isEmpty)
                Spacer()
                Toggle(model.speech.hasPrefix("ar") ? L("ترجمة للإنجليزية", "Into English") : L("ترجمة للعربية", "Into Arabic"), isOn: $model.translate).toggleStyle(.switch).controlSize(.small).fixedSize()
            }
        }
    }
    private var betterBar: some View {
        HStack(spacing: 10) {
            switch model.better {
            case .absent:
                Text(L("محرك أدق للعربي، يعمل على جهازك بعد تنزيله مرة واحدة.", "A better engine for Arabic. It runs on this Mac after one download.")).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button(L("نزّله (\(Model.size.gigabytes) جيجابايت)", "Download (\(Model.size.gigabytes) GB)")) { model.getBetter() }
            case .downloading(let p):
                ProgressView(value: p) { Text(L("ينزل المحرك الأدق، ويمكنك العمل الآن: ", "Downloading. You can work meanwhile: ") + "\(Int(p * 100))%") }
            case .loading: ProgressView().controlSize(.small); Text(L("يجهّز المحرك الأدق…", "Starting the better engine…")); Spacer()
            case .ready: EmptyView()
            }
        }.font(.callout).padding(12).background(.quaternary.opacity(0.5))
    }
    private var remembered: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("ما تعلّمه من تصحيحك", "Learned from your corrections")).font(.headline)
            if model.memory.rules.isEmpty { Text(L("لا شيء بعد. صحح أي كلمة في النص.", "Nothing yet. Correct any word in the text.")).foregroundStyle(.secondary) }
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(model.memory.rules) { r in
                        HStack { Text(r.right); Text(r.wrong).strikethrough().foregroundStyle(.secondary); Spacer()
                            Button { model.forget(r) } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain).foregroundStyle(.secondary).help(L("انسه", "Forget")) }
                    }
                }
            }.frame(maxHeight: 220)
        }.padding(14).frame(width: 300).environment(\.layoutDirection, arabicUI ? .rightToLeft : .leftToRight)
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

/// A line of the text that can be corrected in place. AppKit's own text view, because a SwiftUI text field keeps Arabic on the left.
struct EditableLine: NSViewRepresentable {
    let text: String, rtl: Bool, done: (String) -> Void

    final class Field: NSTextView {
        override var acceptableDragTypes: [NSPasteboard.PasteboardType] { [] }       // a sound file dropped on a line is still a sound file
        override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric) }
        func height(_ width: CGFloat) -> CGFloat {
            guard let c = textContainer, let l = layoutManager else { return 0 }
            if c.size.width != width { c.size = NSSize(width: width, height: .greatestFiniteMagnitude) }
            l.ensureLayout(for: c); return ceil(l.usedRect(for: c).height)
        }
    }
    final class Coordinator: NSObject, NSTextViewDelegate {
        var line: EditableLine
        init(_ l: EditableLine) { line = l }
        func textDidChange(_ n: Notification) { (n.object as? NSView)?.invalidateIntrinsicContentSize() }
        func textDidEndEditing(_ n: Notification) { if let v = n.object as? NSTextView { line.done(v.string) } }
        func textView(_ v: NSTextView, doCommandBy command: Selector) -> Bool {
            switch command {
            case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)): break
            case #selector(NSResponder.cancelOperation(_:)): v.string = line.text
            default: return false
            }
            v.window?.makeFirstResponder(nil); return true
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> Field {
        let v = Field(usingTextLayoutManager: false)
        v.isRichText = false; v.importsGraphics = false; v.allowsUndo = true; v.drawsBackground = false
        v.isVerticallyResizable = false; v.isHorizontallyResizable = false
        v.textContainerInset = .zero; v.textContainer?.lineFragmentPadding = 0; v.textContainer?.widthTracksTextView = true
        // Nothing may change a word by itself here: the app learns from every change.
        v.isAutomaticSpellingCorrectionEnabled = false; v.isAutomaticTextReplacementEnabled = false; v.isAutomaticTextCompletionEnabled = false
        v.isAutomaticQuoteSubstitutionEnabled = false; v.isAutomaticDashSubstitutionEnabled = false; v.isContinuousSpellCheckingEnabled = false
        v.string = text; dress(v); v.delegate = context.coordinator
        return v
    }
    func updateNSView(_ v: Field, context: Context) {
        let turned = context.coordinator.line.rtl != rtl
        context.coordinator.line = self; if turned { dress(v) }
    }
    func sizeThatFits(_ p: ProposedViewSize, nsView v: Field, context: Context) -> CGSize? {
        let w = min(max(p.width ?? 400, 1), 4000); return CGSize(width: w, height: v.height(w))
    }
    private func dress(_ v: NSTextView) {
        let s = NSMutableParagraphStyle()
        s.lineSpacing = 4; s.baseWritingDirection = rtl ? .rightToLeft : .leftToRight; s.alignment = rtl ? .right : .left
        let look: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.labelColor, .paragraphStyle: s]
        v.defaultParagraphStyle = s; v.typingAttributes = look
        v.textStorage?.setAttributes(look, range: NSRange(location: 0, length: v.textStorage?.length ?? 0))
    }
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
                    await MainActor.run { model.setTranslation(next.id, of: next.text, r.targetText) }
                }
            } catch is CancellationError {} catch {
                trace("translation error \(error)")
                await MainActor.run { model.problem = L("الترجمة غير جاهزة: ", "Translation is not ready: ") + error.localizedDescription; model.translate = false }
            }
        }
    }
}
