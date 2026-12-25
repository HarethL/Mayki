# Copyright (c) 2026 Harith Alammash
# compare.py <engine> <set>: transcribes the fetched clips on a Linux machine and prints file, seconds, text.
import glob, sys, time, wave
import numpy as np
engine, name = sys.argv[1:3]
if engine.startswith("cohere"):
    from mlx_audio.stt.utils import load_model
    m = load_model({"cohere-nano": "mlx-community/cohere-transcribe-2.0-nano-8bit", "cohere-2b": "mlx-community/cohere-transcribe-2.0-8bit"}[engine])
    say = lambda f: m.generate(f, language="ar").text
else:
    from faster_whisper import WhisperModel
    m = WhisperModel({"whisper-turbo": "large-v3-turbo", "whisper-large": "large-v3"}[engine], device="cpu", compute_type="int8", cpu_threads=4)
    say = lambda f: " ".join(x.text for x in m.transcribe(np.frombuffer(wave.open(f).readframes(10**9), np.int16).astype(np.float32) / 32768, language="ar", beam_size=1)[0])
for f in sorted(glob.glob(name + "/*.wav")):
    s = time.time(); t = say(f).replace("\n", " "); print(f, round(time.time() - s, 1), t, sep="\t", flush=True)
