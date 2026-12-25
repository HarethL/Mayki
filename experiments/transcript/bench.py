# Copyright (c) 2026 Harith Alammash
# Fetches public Arabic samples (nothing is stored in the repository) and scores a transcriber.
import json, os, re, subprocess, sys, urllib.parse, urllib.request
SETS = {"fleurs": ("google/fleurs", "ar_eg", "test"), "sada": ("khaledalganem/sada2022", None, None), "uae": ("UBC-NLP/Casablanca", "UAE", "test")}
def get(u): return urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "bench"}), timeout=60).read()
def api(p, **q): return json.loads(get(f"https://datasets-server.huggingface.co/{p}?" + urllib.parse.urlencode(q)))
def fetch(name, n):
    ds, cfg, split = SETS[name]; os.makedirs(name, exist_ok=True)
    s = api("splits", dataset=ds)["splits"]
    if not cfg: pick = next((x for x in s if x["split"] == "test"), s[-1]); cfg, split = pick["config"], pick["split"]
    print(name, "splits", [(x["config"], x["split"]) for x in s][:6], "using", cfg, split)
    refs, seconds, off = {}, 0, 0
    while len(refs) < n and off < 600:
        d = api("rows", dataset=ds, config=cfg, split=split, offset=off, length=50); off += 50
        if off == 50: print({k: (str(v)[:80]) for k, v in d["rows"][0]["row"].items()})
        for r in d["rows"]:
            row = r["row"]; a = next((v for v in row.values() if isinstance(v, list) and v and isinstance(v[0], dict) and "src" in v[0]), None)
            t = next((row[k] for k in ("transcription", "ProcessedText", "cleaned_text", "text", "sentence", "GroundTruthText") if row.get(k)), None)
            if not a or not t or len(t.split()) < 5: continue
            i = len(refs); raw = f"{name}/{i}.raw"; open(raw, "wb").write(get(a[0]["src"]))
            wav = f"{name}/{i:03}.wav"
            if subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", raw, wav]).returncode: continue
            seconds += os.path.getsize(wav) / 32000; refs[wav] = t
            if len(refs) >= n: break
    json.dump({"refs": refs, "seconds": seconds}, open(f"{name}/refs.json", "w"), ensure_ascii=False); print(name, len(refs), "clips", round(seconds), "s")
def norm(t):
    t = re.sub("[\u064b-\u0652\u0670\u0640]", "", t); t = re.sub("[أإآٱ]", "ا", t).replace("ى", "ي").replace("ة", "ه").replace("ؤ", "و").replace("ئ", "ي")
    return re.sub(r"[^\w\s]", " ", t.lower()).translate(str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")).split()
def dist(a, b):
    p = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        c = [i]
        for j, y in enumerate(b, 1): c.append(min(p[j] + 1, c[-1] + 1, p[j-1] + (x != y)))
        p = c
    return p[-1]
def score(name, tsv):
    j = json.load(open(f"{name}/refs.json")); err = words = 0; took = 0.0; shown = 0; empty = 0
    for line in open(tsv):
        f, s, h = (line.rstrip("\n").split("\t") + ["", ""])[:3]
        if f not in j["refs"]: continue
        r, g = norm(j["refs"][f]), norm(h); e = dist(r, g); err += e; words += len(r); took += float(s); empty += not g
        if shown < 6: print(f"  REF {j['refs'][f]}\n  HYP {h}"); shown += 1
    print(f"RESULT {tsv} words={words} WER={100*err/max(words,1):.1f}% audio={j['seconds']:.0f}s took={took:.0f}s empty={empty}")
if sys.argv[1] == "fetch": fetch(sys.argv[2], int(sys.argv[3]))
else: score(sys.argv[2], sys.argv[3])
