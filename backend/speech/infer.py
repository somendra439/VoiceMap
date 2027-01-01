"""One offline inference. stdin contains verified 16 kHz mono signed PCM only."""
import json
from pathlib import Path
import sys


def infer():
    import numpy as np
    from faster_whisper import WhisperModel

    raw = sys.stdin.buffer.read(1920001)
    if not raw or len(raw) > 1920000 or len(raw) % 2:
        return {"error": "invalid_audio"}
    audio = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768
    if np.max(np.abs(audio)) < 0.003:
        return {"error": "no_speech"}
    model = WhisperModel(str(Path(__file__).resolve().parents[1] / ".local/base"),
                         device="cpu", compute_type="int8", cpu_threads=4,
                         local_files_only=True, num_workers=1)
    segments, info = model.transcribe(audio, task="transcribe", language=None,
                                      beam_size=3, vad_filter=True, temperature=0,
                                      condition_on_previous_text=False)
    text = " ".join(s.text.strip() for s in segments
                    if s.no_speech_prob < 0.6 and s.avg_logprob >= -1
                    and s.compression_ratio < 2.4).strip()
    if not text or info.language_probability < 0.35:
        return {"error": "no_speech"}
    return {"transcript": text, "detectedLanguage": info.language}


if __name__ == "__main__":
    try:
        result = infer()
    except Exception:
        result = {"error": "unavailable"}
    print(json.dumps(result))
