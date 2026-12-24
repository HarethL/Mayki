// Copyright (c) 2026 Harith Alammash
import Foundation

/// Whole labels of a mic button in languages other than English and Arabic, which MuteLabel handles itself.
/// Only a complete match counts, so "mute this person" never does. An unknown label shows as "unclear", never as a guess.
/// The same words as windows/src/MuteWords.cs.
public enum MuteWords {
    /// Pressing it mutes, so the mic is open now.
    static let muteRow =
        "couper le micro|couper le son|couper mon micro|désactiver le micro|désactiver le microphone|désactiver le son|" +
        "silenciar|silenciar micrófono|silenciar el micrófono|desactivar micrófono|desactivar el micrófono|desactivar audio|" +
        "stummschalten|stumm schalten|mikrofon stummschalten|mikrofon deaktivieren|mikrofon ausschalten|ativar mudo|" +
        "desativar microfone|desativar o microfone|desativar áudio|desativar som|silenciar microfone|silenciar o microfone|" +
        "disattiva microfono|disattiva il microfono|disattiva audio|sesi kapat|sessize al|mikrofonu kapat|" +
        "mikrofonun sesini kapat|mikrofonu sessize al|выключить микрофон|отключить микрофон|выключить звук|отключить звук|" +
        "خاموش کریں|مائیک بند کریں|مائیکروفون بند کریں|مائیک خاموش کریں|مائیکروفون خاموش کریں|म्यूट करें|" +
        "माइक म्यूट करें|माइक बंद करें|माइक्रोफ़ोन बंद करें|माइक्रोफ़ोन म्यूट करें|bisukan|bisukan mikrofon|" +
        "matikan mikrofon|nonaktifkan mikrofon|matikan suara|静音|麦克风静音|将麦克风静音|" +
        "关闭麦克风|靜音|將麥克風靜音|關閉麥克風|ミュート|マイクをミュート|" +
        "マイクをミュートにする|マイクをオフにする|음소거|마이크 음소거|마이크 끄기"

    /// Pressing it unmutes, so the mic is muted now.
    static let unmuteRow =
        "activer le micro|activer le microphone|activer le son|réactiver le micro|réactiver le son|rétablir le son|" +
        "reactivar audio|reactivar micrófono|activar micrófono|activar el micrófono|activar audio|cancelar silencio|" +
        "desactivar silencio|stummschaltung aufheben|stummschaltung des mikrofons aufheben|mikrofon aktivieren|mikrofon einschalten|desativar mudo|" +
        "ativar microfone|ativar o microfone|ativar áudio|ativar som|reativar microfone|attiva microfono|" +
        "attiva il microfono|attiva audio|riattiva audio|riattiva microfono|sesi aç|sessizden çıkar|" +
        "mikrofonu aç|mikrofonun sesini aç|включить микрофон|включить звук|خاموشی ختم کریں|غیر خاموش کریں|" +
        "مائیک کھولیں|مائیک آن کریں|مائیکروفون آن کریں|مائیکروفون کھولیں|अनम्यूट करें|माइक अनम्यूट करें|" +
        "माइक चालू करें|माइक्रोफ़ोन चालू करें|माइक्रोफ़ोन अनम्यूट करें|suarakan|bunyikan|suarakan mikrofon|" +
        "bunyikan mikrofon|nyalakan mikrofon|aktifkan mikrofon|hidupkan mikrofon|取消静音|取消麦克风静音|" +
        "打开麦克风|开启麦克风|取消靜音|解除靜音|取消麥克風靜音|開啟麥克風|" +
        "ミュート解除|ミュートを解除|ミュートを解除する|マイクのミュートを解除|マイクのミュートを解除する|マイクをオンにする|" +
        "음소거 해제|마이크 음소거 해제|마이크 켜기"

    /// Needed in browsers, where a video player has a mute button too.
    static let micRow = "micro|micró|mikro|микрофон|مائیک|माइक|麦克风|麥克風|マイク|마이크"

    static func set(_ row: String) -> Set<String> { Set(row.split(separator: "|").map { MuteLabel.normalize(String($0)) }) }
    static let mute = set(muteRow), unmute = set(unmuteRow), mic = Array(set(micRow))

    static func find(_ normalized: String, needMicWord: Bool) -> MicState {
        // Zoom adds the state after a comma: "Stummschalten, derzeit ...".
        let n = (normalized.split(whereSeparator: { ",،，、".contains($0) }).first.map(String.init) ?? "").trimmingCharacters(in: .whitespaces)
        if needMicWord && !mic.contains(where: { n.contains($0) }) { return .unknown }
        return unmute.contains(n) ? .muted : mute.contains(n) ? .open : .unknown
    }

    public static var overlap: Bool { !mute.isDisjoint(with: unmute) }
}
