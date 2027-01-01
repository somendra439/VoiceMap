"""Optional offline test generator. Only artificial phrases enter these files."""
import ctypes as c
from pathlib import Path
import subprocess

import espeakng_loader as loader

root = Path(__file__).resolve().parents[1] / ".local"
synth = loader.load_library()
rate = synth.espeak_Initialize(2, 0, str(Path(loader.get_data_path()).parent).encode(), 0)
assert rate > 0
samples = bytearray()


@c.CFUNCTYPE(c.c_int, c.c_void_p, c.c_int, c.c_void_p)
def collect(data, count, events):
    if data and count:
        samples.extend(c.string_at(data, count * 2))
    return 0


synth.espeak_SetSynthCallback(collect)
synth.espeak_SetParameter(1, 145, 0)
for name, parts in {
    "en": [("en-us", "Good morning. The train arrives at the station at nine o'clock.")],
    "hi": [("hi", "नमस्ते दोस्तों। आज मौसम बहुत अच्छा है। हम बाजार जा रहे हैं।")],
    "mixed": [("hi", "नमस्ते दोस्तों। आज हम"), ("en-us", "the railway station"), ("hi", "जा रहे हैं।")],
    "mix2": [("en-us", "Good morning everyone. This is the voice map test."),
             ("hi", "आज मौसम अच्छा है।"), ("en-us", "The train is ready to leave.")],
    "silent": [],
}.items():
    samples.clear()
    for voice, phrase in parts:
        assert synth.espeak_SetVoiceByName(voice.encode()) == 0
        text = phrase.encode()
        assert synth.espeak_Synth(text, c.c_size_t(len(text)+1), 0, 1, 0, 1, None, None) == 0
    samples.extend(bytes(rate))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(rate),
                    "-i", "pipe:0", "-ar", "44100", "-c:a", "aac", "-b:a", "64k",
                    str(root / f"fixture-{name}.m4a")], input=samples, check=True)
    print(name, round(len(samples) / (2 * rate), 2))
