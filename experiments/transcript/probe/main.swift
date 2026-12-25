import AVFoundation
import Foundation
import Speech
import Translation

func ids(_ l: [Locale]) -> String { l.map { $0.identifier(.bcp47) }.sorted().joined(separator: " ") }
print("SpeechTranscriber available", SpeechTranscriber.isAvailable)
print("SpeechTranscriber:", ids(await SpeechTranscriber.supportedLocales))
print("DictationTranscriber:", ids(await DictationTranscriber.supportedLocales))
print("SFSpeech:", ids(Array(SFSpeechRecognizer.supportedLocales())))
for l in ["ar-SA", "ar-AE", "en-US"] { print("SFSpeech on device", l, SFSpeechRecognizer(locale: Locale(identifier: l))?.supportsOnDeviceRecognition as Any) }
let av = LanguageAvailability()
print("Translation:", await av.supportedLanguages.map { $0.maximalIdentifier }.sorted().joined(separator: " "))
print("ar>en", await av.status(from: .init(identifier: "ar"), to: .init(identifier: "en")), "en>ar", await av.status(from: .init(identifier: "en"), to: .init(identifier: "ar")))
let t = DictationTranscriber(locale: Locale(identifier: "ar-SA"), preset: .longDictation)
print("ar-SA asset", await AssetInventory.status(forModules: [t]))
do {
    if let r = try await AssetInventory.assetInstallationRequest(supporting: [t]) { let s = Date(); try await r.downloadAndInstall(); print("installed in", Date().timeIntervalSince(s)) }
    print("ar-SA asset", await AssetInventory.status(forModules: [t]))
} catch { print("install error", error) }
