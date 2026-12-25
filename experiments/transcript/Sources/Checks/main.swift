// Copyright (c) 2026 Harith Alammash
import Foundation
import Words

var bad = 0
func check(_ what: String, _ ok: Bool) { print(ok ? "ok    \(what)" : "FAIL  \(what)"); if !ok { bad += 1 } }
let common: Set = ["بعد", "كلمات", "جدول", "المشروع"]
let isWord = { (w: String) in common.contains(w) }

var m = Memory()
m.learn(from: "راجعنا مشروع نجمه الساحل اليوم", to: "راجعنا مشروع نجمة الساحلية اليوم", isWord: isWord)
check("a corrected name is learned", m.rules.count == 1 && m.rules[0].right == "نجمة الساحلية")
check("and used the next time", m.apply("وصلنا نجمه الساحل، أمس") == "وصلنا نجمة الساحلية، أمس")
check("with a letter written on it", m.apply("تقرير ونجمه الساحل") == "تقرير ونجمة الساحلية")
check("other words stay", m.apply("الساحل بعيد") == "الساحل بعيد")

m = Memory()
m.learn(from: "في بعد الكلمات", to: "في بعض الكلمات", isWord: isWord)
check("an everyday word is not changed after one correction", m.apply("بعد الاجتماع") == "بعد الاجتماع")
m.learn(from: "بعد الناس", to: "بعض الناس", isWord: isWord)
check("but after two", m.apply("بعد الأيام") == "بعض الأيام")
m.learn(from: "بعض الاجتماع", to: "بعد الاجتماع", isWord: isWord)
check("putting it back removes the rule", m.rules.isEmpty)

m = Memory()
m.learn(from: "Prem Vira جاهز", to: "Primavera جاهز", isWord: isWord)
check("Latin letters, any case", m.apply("على prem vira.") == "على Primavera.")
m.learn(from: "كلمة", to: "كلمة وزيادة", isWord: isWord)
check("added words teach nothing", m.rules.count == 1)
let back = try JSONDecoder().decode(Memory.self, from: JSONEncoder().encode(m))
check("kept between runs", back == m)

func tone(_ s: Double, _ v: Float) -> [Float] { (0 ..< Int(s * 16000)).map { v * Float(sin(Double($0) * 0.2)) } }
func cut(_ x: [Float]) -> [Double] {
    var s = Segmenter(), out: [[Float]] = [], i = 0
    while i < x.count { out += s.add(Array(x[i ..< min(i + 1365, x.count)])); i += 1365 }
    if let l = s.finish() { out.append(l) }
    return out.map { Double($0.count) / 16000 }
}
let two = cut(tone(1, 0.0005) + tone(2, 0.1) + tone(1.5, 0.0005) + tone(3, 0.1) + tone(1, 0.0005))
check("two sentences, silence left out: \(two)", two.count == 2 && two[0] > 2 && two[0] < 3.2 && two[1] > 3 && two[1] < 4.2)
check("silence gives nothing", cut(tone(5, 0.0005)).isEmpty)
check("a click gives nothing", cut(tone(1, 0.0005) + tone(0.06, 0.3) + tone(2, 0.0005)).isEmpty)
check("a short pause does not cut", cut(tone(1, 0.1) + tone(0.4, 0.0005) + tone(1, 0.1)).count == 1)
let long = cut(tone(70, 0.1))
check("long speech is cut before the limit: \(long)", long.count == 3 && long.allSatisfy { $0 <= 28.1 } && abs(long.reduce(0, +) - 70) < 0.2)
if bad > 0 { print("\(bad) FAILED"); exit(1) }
print("ALL PASSED")
