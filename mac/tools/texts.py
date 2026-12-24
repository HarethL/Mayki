# Copyright (c) 2026 Harith Alammash
# Writes Texts.swift and MuteWords.swift from the Windows files, so both versions say the same. Run it after changing those.
import re
import os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)),".."))
S="../windows/src/"
mw=open(S+"MuteWords.cs",encoding="utf-8-sig").read()
def const(n):
    b=re.search(r"const string "+n+r" =(.*?);",mw,re.S).group(1)
    return "".join(re.findall(r'"([^"]*)"',b))
def rows(s,per=6):
    w=s.split("|"); return " +\n".join('        "'+"|".join(w[i:i+per])+("|" if i+per<len(w) else "")+'"' for i in range(0,len(w),per))
open("Sources/MaykiCore/MuteWords.swift","w").write('''// Copyright (c) 2026 Harith Alammash
import Foundation

/// Whole labels of a mic button in languages other than English and Arabic, which MuteLabel handles itself.
/// Only a complete match counts, so "mute this person" never does. An unknown label shows as "unclear", never as a guess.
/// The same words as windows/src/MuteWords.cs.
public enum MuteWords {
    /// Pressing it mutes, so the mic is open now.
    static let muteRow =
%s

    /// Pressing it unmutes, so the mic is muted now.
    static let unmuteRow =
%s

    /// Needed in browsers, where a video player has a mute button too.
    static let micRow = "%s"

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
'''%(rows(const("Mute")),rows(const("Unmute")),const("Mic")))
tx=open(S+"Texts.cs",encoding="utf-8-sig").read()
keys=[k.strip() for k in re.search(r"enum T\s*\{(.*?)\}",tx,re.S).group(1).split(",")]
new={
"ar":("تلقائي (لغة الماك)","التشغيل عند تسجيل الدخول","لتغييره اضغط على المربع ثم اضغط الاختصار الجديد: ⌃ مع ⌥ أو ⇧ أو ⌘، ثم حرف.","قراءة زر الكتم في كل تطبيق","اختياري. يحتاج إذن تسهيلات الاستخدام، وقد يطلب الماك موافقة مسؤول. بدونه يعمل مايكي ويكتم مايك الماك كله.","يحتاج الخيار السابق وإذن المايك. يسمع مايكي قوة الصوت فقط أثناء الكتم، ولا يحفظ شيئًا.","فتح إعدادات الإذن"),
"en":("Automatic (Mac language)","Open at login","To change it, click the box and press the new keys: ⌃ with ⌥, ⇧ or ⌘, plus a letter.","Read the mute button of each app","Optional. Needs the Accessibility permission, and your Mac may ask for an administrator. Without it Mayki still works and mutes the mic for the whole Mac.","Needs the option above and the Microphone permission. Mayki only measures loudness while you are muted and keeps nothing.","Open permission settings"),
"fr":("Automatique (langue du Mac)","Ouvrir à la connexion","Pour le changer, cliquez dans la case et appuyez sur ⌃ avec ⌥, ⇧ ou ⌘, plus une lettre.","Lire le bouton micro de chaque app","Facultatif. Nécessite l'autorisation Accessibilité ; le Mac peut demander un administrateur. Sans elle, Mayki fonctionne et coupe le micro pour tout le Mac.","Nécessite l'option ci-dessus et l'autorisation Microphone. Mayki mesure seulement le volume quand vous êtes coupé et ne garde rien.","Ouvrir les réglages d'autorisation"),
"es":("Automático (idioma del Mac)","Abrir al iniciar sesión","Para cambiarlo, haga clic en el cuadro y pulse ⌃ con ⌥, ⇧ o ⌘, más una letra.","Leer el botón de silencio de cada app","Opcional. Necesita el permiso de Accesibilidad y el Mac puede pedir un administrador. Sin él, Mayki funciona y silencia el micrófono en todo el Mac.","Necesita la opción anterior y el permiso de Micrófono. Mayki solo mide el volumen mientras está silenciado y no guarda nada.","Abrir ajustes de permisos"),
"de":("Automatisch (Mac-Sprache)","Bei der Anmeldung öffnen","Zum Ändern ins Feld klicken und ⌃ mit ⌥, ⇧ oder ⌘ plus einen Buchstaben drücken.","Stummtaste jeder App lesen","Optional. Braucht die Berechtigung Bedienungshilfen; der Mac kann nach einem Administrator fragen. Ohne sie funktioniert Mayki und schaltet das Mikrofon für den ganzen Mac stumm.","Braucht die Option darüber und die Mikrofon-Berechtigung. Mayki misst nur die Lautstärke, während du stumm bist, und speichert nichts.","Berechtigungen öffnen"),
"pt":("Automático (idioma do Mac)","Abrir ao iniciar a sessão","Para mudar, clique na caixa e pressione ⌃ com ⌥, ⇧ ou ⌘, mais uma letra.","Ler o botão de mudo de cada app","Opcional. Precisa da permissão de Acessibilidade, e o Mac pode pedir um administrador. Sem ela, o Mayki funciona e silencia o microfone em todo o Mac.","Precisa da opção acima e da permissão de Microfone. O Mayki só mede o volume enquanto você está mudo e não guarda nada.","Abrir ajustes de permissão"),
"tr":("Otomatik (Mac dili)","Oturum açılınca başlat","Değiştirmek için kutuya tıklayın; ⌃ ile ⌥, ⇧ veya ⌘ ve bir harfe basın.","Her uygulamanın sessiz düğmesini oku","İsteğe bağlı. Erişilebilirlik izni gerekir ve Mac yönetici isteyebilir. İzin olmadan da Mayki çalışır ve mikrofonu tüm Mac'te kapatır.","Üstteki seçenek ve Mikrofon izni gerekir. Mayki yalnızca mikrofon kapalıyken ses düzeyini ölçer, hiçbir şey saklamaz.","İzin ayarlarını aç"),
"ru":("Автоматически (язык Mac)","Открывать при входе","Чтобы изменить, щёлкните поле и нажмите ⌃ вместе с ⌥, ⇧ или ⌘ и букву.","Читать кнопку микрофона в приложениях","Необязательно. Нужно разрешение «Универсальный доступ», и Mac может запросить администратора. Без него Mayki работает и отключает микрофон на всём Mac.","Нужны параметр выше и разрешение «Микрофон». Mayki лишь измеряет громкость, пока микрофон выключен, и ничего не хранит.","Открыть настройки разрешений"),
"ur":("خودکار (میک کی زبان)","لاگ اِن پر کھولیں","بدلنے کے لیے خانے پر کلک کریں، پھر ⌃ کے ساتھ ⌥، ⇧ یا ⌘ اور ایک حرف دبائیں۔","ہر ایپ کا میوٹ بٹن پڑھیں","اختیاری۔ ایکسیسبلٹی کی اجازت درکار ہے اور میک ایڈمنسٹریٹر مانگ سکتا ہے۔ اس کے بغیر بھی Mayki چلتا ہے اور پورے میک کا مائیک بند کرتا ہے۔","اوپر والا اختیار اور مائیکروفون کی اجازت درکار ہے۔ Mayki صرف مائیک بند ہونے پر آواز کی سطح ناپتا ہے اور کچھ محفوظ نہیں کرتا۔","اجازت کی ترتیبات کھولیں"),
"hi":("अपने आप (Mac की भाषा)","लॉगिन पर खोलें","बदलने के लिए बॉक्स पर क्लिक करें, फिर ⌃ के साथ ⌥, ⇧ या ⌘ और एक अक्षर दबाएँ।","हर ऐप का म्यूट बटन पढ़ें","वैकल्पिक। ऐक्सेसिबिलिटी की अनुमति चाहिए और Mac ऐडमिनिस्ट्रेटर माँग सकता है। इसके बिना भी Mayki चलता है और पूरे Mac का माइक म्यूट करता है।","ऊपर का विकल्प और माइक्रोफ़ोन की अनुमति चाहिए। Mayki केवल म्यूट रहने पर आवाज़ का स्तर मापता है और कुछ नहीं रखता।","अनुमति सेटिंग खोलें"),
"id":("Otomatis (bahasa Mac)","Buka saat masuk","Untuk mengubahnya, klik kotak lalu tekan ⌃ dengan ⌥, ⇧ atau ⌘, ditambah satu huruf.","Baca tombol bisukan di tiap aplikasi","Opsional. Perlu izin Aksesibilitas, dan Mac mungkin meminta administrator. Tanpa izin itu Mayki tetap berjalan dan membisukan mikrofon untuk seluruh Mac.","Perlu opsi di atas dan izin Mikrofon. Mayki hanya mengukur kerasnya suara saat dibisukan dan tidak menyimpan apa pun.","Buka pengaturan izin"),
"zh":("自动（Mac 语言）","登录时打开","要更改，请点击方框，然后按 ⌃ 加 ⌥、⇧ 或 ⌘，再加一个字母。","读取各应用的静音按钮","可选。需要“辅助功能”权限，Mac 可能要求管理员批准。没有它 Mayki 也能工作，并可将整台 Mac 的麦克风静音。","需要上面的选项和“麦克风”权限。Mayki 只在静音时测量音量，不保存任何内容。","打开权限设置"),
}
# The Mac part of the first-run guide: what works without a permission, and the optional one.
guide={
"ar":('يعمل بدون أي إذن', 'مايكي يعرف أي تطبيق يستخدم المايك، وزر الكتم يكتم المايك في الماك كله. ويبقى اللون برتقاليًا حتى تكتم من مايكي، لأنه لا يرى زر الكتم داخل التطبيق.', 'تبي أخضر وأحمر لكل تطبيق؟ (اختياري)', 'اسمح لمايكي بقراءة زر الكتم من إعدادات الخصوصية. قد يطلب الماك موافقة مسؤول، فإن لم تتوفر فاتركه.', 'في الماك يكون هذا التنبيه مطفأ حتى تشغّله من الخيارات، ويحتاج إذني تسهيلات الاستخدام والمايك.'),
"en":('Works without any permission', "Mayki sees which app uses the mic, and its button mutes the mic for the whole Mac. The colour stays amber until you mute with Mayki, because it can't see the mute button inside the app.", 'Want green and red for each app? (optional)', "Let Mayki read the mute button in the privacy settings. Your Mac may ask for an administrator. If you don't have one, just skip this.", 'On a Mac this alert is off until you turn it on in the options. It needs the Accessibility and Microphone permissions.'),
"fr":('Fonctionne sans aucune autorisation', "Mayki voit quelle app utilise le micro, et son bouton coupe le micro pour tout le Mac. La couleur reste ambre tant que vous ne coupez pas avec Mayki, car il ne voit pas le bouton de l'app.", 'Vert et rouge pour chaque app ? (facultatif)', 'Autorisez Mayki à lire le bouton micro dans les réglages de confidentialité. Le Mac peut demander un administrateur. Sinon, ignorez cette étape.', "Sur Mac, cette alerte est désactivée jusqu'à ce que vous l'activiez dans les options. Elle nécessite les autorisations Accessibilité et Microphone."),
"es":('Funciona sin ningún permiso', 'Mayki ve qué app usa el micrófono y su botón lo silencia en todo el Mac. El color sigue ámbar hasta que silencie con Mayki, porque no ve el botón de la app.', '¿Verde y rojo para cada app? (opcional)', 'Permita que Mayki lea el botón de silencio en los ajustes de privacidad. El Mac puede pedir un administrador. Si no lo tiene, omita este paso.', 'En el Mac esta alerta está apagada hasta que la active en las opciones. Necesita los permisos de Accesibilidad y Micrófono.'),
"de":('Funktioniert ohne Berechtigung', 'Mayki sieht, welche App das Mikrofon benutzt, und schaltet es per Taste für den ganzen Mac stumm. Die Farbe bleibt orange, bis du mit Mayki stummschaltest, weil es die Taste in der App nicht sieht.', 'Grün und Rot für jede App? (optional)', 'Erlaube Mayki in den Datenschutz-Einstellungen, die Stummtaste zu lesen. Der Mac kann nach einem Administrator fragen. Ohne ihn überspring das einfach.', 'Auf dem Mac ist diese Warnung aus, bis du sie in den Optionen einschaltest. Sie braucht die Berechtigungen Bedienungshilfen und Mikrofon.'),
"pt":('Funciona sem nenhuma permissão', 'O Mayki vê qual app usa o microfone, e o botão dele silencia o microfone em todo o Mac. A cor fica âmbar até você silenciar pelo Mayki, porque ele não vê o botão do app.', 'Verde e vermelho para cada app? (opcional)', 'Permita que o Mayki leia o botão de mudo nos ajustes de privacidade. O Mac pode pedir um administrador. Se não tiver, pule esta etapa.', 'No Mac este alerta fica desligado até você ativá-lo nas opções. Ele precisa das permissões de Acessibilidade e Microfone.'),
"tr":('Hiçbir izin olmadan çalışır', "Mayki mikrofonu hangi uygulamanın kullandığını görür, düğmesi mikrofonu tüm Mac'te kapatır. Uygulamadaki düğmeyi göremediği için, Mayki ile kapatana kadar renk turuncu kalır.", 'Her uygulama için yeşil ve kırmızı? (isteğe bağlı)', "Gizlilik ayarlarında Mayki'nin sessiz düğmesini okumasına izin verin. Mac yönetici isteyebilir. Yöneticiniz yoksa bu adımı geçin.", "Mac'te bu uyarı, seçeneklerden açana kadar kapalıdır. Erişilebilirlik ve Mikrofon izinleri gerekir."),
"ru":('Работает без разрешений', 'Mayki видит, какое приложение использует микрофон, а его кнопка отключает микрофон на всём Mac. Цвет остаётся оранжевым, пока вы не отключите его через Mayki: кнопку внутри приложения он не видит.', 'Зелёный и красный для каждого приложения? (необязательно)', 'Разрешите Mayki читать кнопку микрофона в настройках конфиденциальности. Mac может запросить администратора. Если его нет, пропустите этот шаг.', 'На Mac это предупреждение выключено, пока вы не включите его в параметрах. Нужны разрешения «Универсальный доступ» и «Микрофон».'),
"ur":('کسی اجازت کے بغیر چلتا ہے', 'Mayki دیکھتا ہے کہ کون سی ایپ مائیک استعمال کر رہی ہے، اور اس کا بٹن پورے میک کا مائیک بند کرتا ہے۔ جب تک آپ Mayki سے بند نہ کریں رنگ نارنجی رہتا ہے، کیونکہ وہ ایپ کے اندر کا بٹن نہیں دیکھ سکتا۔', 'ہر ایپ کے لیے سبز اور سرخ؟ (اختیاری)', 'رازداری کی ترتیبات میں Mayki کو میوٹ بٹن پڑھنے کی اجازت دیں۔ میک ایڈمنسٹریٹر مانگ سکتا ہے۔ نہ ہو تو اسے چھوڑ دیں۔', 'میک پر یہ انتباہ اس وقت تک بند رہتا ہے جب تک آپ اسے اختیارات سے آن نہ کریں۔ اسے ایکسیسبلٹی اور مائیکروفون کی اجازت چاہیے۔'),
"hi":('बिना किसी अनुमति के चलता है', 'Mayki देखता है कि कौन सा ऐप माइक उपयोग कर रहा है, और उसका बटन पूरे Mac का माइक म्यूट करता है। जब तक आप Mayki से म्यूट न करें, रंग नारंगी रहता है, क्योंकि वह ऐप के अंदर का बटन नहीं देख सकता।', 'हर ऐप के लिए हरा और लाल? (वैकल्पिक)', 'गोपनीयता सेटिंग में Mayki को म्यूट बटन पढ़ने दें। Mac ऐडमिनिस्ट्रेटर माँग सकता है। न हो तो इसे छोड़ दें।', 'Mac पर यह चेतावनी तब तक बंद रहती है जब तक आप इसे विकल्पों में चालू न करें। इसे ऐक्सेसिबिलिटी और माइक्रोफ़ोन की अनुमति चाहिए।'),
"id":('Berjalan tanpa izin apa pun', 'Mayki melihat aplikasi mana yang memakai mikrofon, dan tombolnya membisukan mikrofon untuk seluruh Mac. Warnanya tetap jingga sampai Anda membisukan lewat Mayki, karena tombol di dalam aplikasi tidak terlihat.', 'Hijau dan merah untuk tiap aplikasi? (opsional)', 'Izinkan Mayki membaca tombol bisukan di pengaturan privasi. Mac mungkin meminta administrator. Jika tidak ada, lewati saja.', 'Di Mac, peringatan ini mati sampai Anda menyalakannya di opsi. Perlu izin Aksesibilitas dan Mikrofon.'),
"zh":('无需任何权限即可使用', 'Mayki 能看到哪个应用在用麦克风，它的按钮会将整台 Mac 的麦克风静音。在您用 Mayki 静音之前颜色保持橙色，因为它看不到应用内的静音按钮。', '想让每个应用都显示绿色和红色？（可选）', '在隐私设置中允许 Mayki 读取静音按钮。Mac 可能要求管理员批准。没有管理员就跳过这一步。', '在 Mac 上，此提醒默认关闭，需在选项中打开，并需要“辅助功能”和“麦克风”权限。')
}
out=[]
low=lambda k:k[0].lower()+k[1:]
for m in re.finditer(r'new Texts\("(\w+)", "([^"]+)", "([^"]+)"(, true)?',tx):
    c,n,row,rtl=m.groups(); w=row.split("|"); assert len(w)==len(keys)
    a=new[c]; w[keys.index("Auto")]=a[0]; w[keys.index("Startup")]=a[1]; w[keys.index("ShortcutHint")]=a[2]; w+=list(a[3:])+list(guide[c])
    assert "indows" not in "|".join(w) and "ویندوز" not in "|".join(w) and "ونڈوز" not in "|".join(w),c
    out.append(f'        Texts("{c}", "{n}", {"true" if rtl else "false"}, "{"|".join(w)}"),')
allk=[low(k) for k in keys]+["access","accessHint","talkHint","openPermission","guideFree","guideFreeText","guideAccess","guideAccessText","guideTalkMac"]
allk=[{"open":"open"}.get(k,k) for k in allk]
open("Sources/MaykiCore/Texts.swift","w").write('''// Copyright (c) 2026 Harith Alammash
import Foundation

/// Order of the words in every language row below. To add a language, add one row.
public enum T: Int, CaseIterable {
    case '''+", ".join(allk[:22])+''',
         '''+", ".join(allk[22:])+'''
}

public struct Texts {
    public let code: String, name: String, rtl: Bool
    let words: [String]
    init(_ code: String, _ name: String, _ rtl: Bool, _ row: String) { self.code = code; self.name = name; self.rtl = rtl; words = row.components(separatedBy: "|") }
    public subscript(t: T) -> String { words[t.rawValue] }
    public var count: Int { words.count }

    public static let all: [Texts] = [
'''+"\n".join(out)+'''
    ]

    /// "auto" follows the languages chosen on the Mac, in their order.
    public static func pick(_ code: String, system: [String] = Locale.preferredLanguages) -> Texts {
        if let t = all.first(where: { $0.code == code }) { return t }
        for l in system { if let t = all.first(where: { l.lowercased().hasPrefix($0.code) }) { return t } }
        return all.first { $0.code == "en" }!
    }
}
''')
