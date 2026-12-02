"""Manual temporary CPU audition. Never invoked by the game or local build."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import urllib.request
import wave

MODEL_BASE = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/"
FILES = {
    "kokoro-v1.0.fp16.onnx": (163527961, "f3a290d384fbb27966d462905c71a46cef9e5fd00516b40df32a0b4afe77ac96"),
    "voices-v1.0.bin": (28214398, "bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d"),
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--temporary-local", action="store_true")
    parser.add_argument("--scratch", type=Path)
    parser.add_argument("--model-dir", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--speakers", nargs="+", default=["dexter", "harry", "debra"])
    args = parser.parse_args()
    if os.environ.get("GITHUB_ACTIONS") != "true" and not (args.temporary_local and args.scratch and args.scratch.is_dir()):
        raise SystemExit("Use an explicitly approved disposable environment; never run during game builds.")
    if not shutil.which("ffmpeg"):
        raise SystemExit("Runner FFmpeg missing; do not silently install tools.")
    import numpy as np
    import onnxruntime as ort
    from kokoro_onnx import Kokoro

    root = Path(__file__).resolve().parents[1]
    profiles = json.loads((root / "data/voice_profiles.json").read_text())
    output = args.output or root / "voice-audition"
    output.mkdir(parents=True, exist_ok=True)
    inventory_path = output / "audition.json"
    inventory = json.loads(inventory_path.read_text()) if inventory_path.exists() else []
    if any(name not in profiles or not profiles[name].get("text") for name in args.speakers):
        raise SystemExit("Each selected speaker needs an authored audition passage")
    with tempfile.TemporaryDirectory(prefix="ht-voice-", dir=args.scratch) as temporary:
        scratch = Path(temporary)
        for filename, (size, digest) in FILES.items():
            path = (args.model_dir or scratch) / filename
            if not args.model_dir:
                with urllib.request.urlopen(MODEL_BASE + filename, timeout=60) as source, path.open("wb") as target:
                    shutil.copyfileobj(source, target)
            if path.stat().st_size != size or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
                raise SystemExit("Model/voice-bank checksum mismatch")
        ort.disable_telemetry_events()
        options = ort.SessionOptions(); options.intra_op_num_threads = 2; options.inter_op_num_threads = 1
        options.log_severity_level = 3  # Keep errors visible; omit repetitive optional constant-folding warnings.
        session = ort.InferenceSession(str((args.model_dir or scratch) / "kokoro-v1.0.fp16.onnx"), options, providers=["CPUExecutionProvider"])
        synthesizer = Kokoro.from_session(session, str((args.model_dir or scratch) / "voices-v1.0.bin"))
        for speaker in args.speakers:
            profile = profiles[speaker]
            style = sum(synthesizer.get_voice_style(name) * weight for name, weight in profile["voice"].items())
            audio, rate = synthesizer.create(profile["text"], voice=style, speed=profile["speed"], lang="en-us")
            if not np.isfinite(audio).all() or len(audio) < rate or np.max(np.abs(audio)) < .01:
                raise SystemExit("Invalid or silent audition")
            pcm = np.clip(audio, -1, 1)
            wav = scratch / (speaker + ".wav")
            with wave.open(str(wav), "wb") as stream:
                stream.setnchannels(1); stream.setsampwidth(2); stream.setframerate(rate)
                stream.writeframes((pcm * 32767).astype("<i2").tobytes())
            destination = output / (speaker + ".ogg")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), "-af", "loudnorm=I=-20:TP=-2:LRA=7", "-c:a", "libvorbis", "-q:a", "3", str(destination)], check=True)
            inventory = [entry for entry in inventory if entry["speaker"] != speaker]
            inventory.append(dict(speaker=speaker, assigned_character=speaker, **profile, seconds=len(audio)/rate, sha256=hashlib.sha256(destination.read_bytes()).hexdigest()))
            inventory_path.write_text(json.dumps(inventory, indent=2) + "\n")
        del synthesizer, session
    (output / "audition.json").write_text(json.dumps(inventory, indent=2) + "\n")
    (output / "METHOD-AND-LICENSE.txt").write_text(
        "Original game dialogue; generic stock Kokoro voices/blends, no actor recordings, cloning or television audio.\n"
        "Kokoro-82M weights: Apache-2.0, https://huggingface.co/hexgrad/Kokoro-82M\n"
        "kokoro-onnx wrapper: MIT, https://github.com/thewh1teagle/kokoro-onnx\n"
        "Only Ogg auditions and records are exported. Speech models/runtime are temporary generation tools, removed after the audition.\n"
        "This audition is not approval of quality or authorization for bulk generation.\n")


if __name__ == "__main__":
    main()
