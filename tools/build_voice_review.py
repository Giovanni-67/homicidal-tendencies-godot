"""Generate only the 30 approval auditions; never invoked by the game/build."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import wave
from voice_audition import FILES

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "voice-audition/character-review-v1"
CONTEXTS = ("ordinary", "emotional", "professional")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def tasks():
    profiles = json.loads((ROOT / "data/voice_profiles.json").read_text())
    samples = json.loads((ROOT / "data/voice_performance_samples.json").read_text())
    assert len(samples) == 10 and set(samples) == set(profiles)
    result = []
    for speaker, sample in samples.items():
        profile = profiles[speaker]
        assert abs(sum(profile["voice"].values()) - 1) < .0001
        for context in CONTEXTS:
            delivery = sample["delivery"][context]
            assert 8 <= len(sample[context].split()) <= 55
            item = dict(speaker=speaker, context=context, text=sample[context],
                        voice=profile["voice"], speed=round(profile["speed"] * delivery["speed"], 4),
                        sentence_pause=delivery["sentence_pause"], clause_pause=.1,
                        model_sha256=FILES["kokoro-v1.0.fp16.onnx"][1],
                        requirements_sha256=sha(ROOT / "tools/voice-requirements.txt"),
                        codec="vorbis-q3-loudnorm-I-20-TP-2-v1")
            item["fingerprint"] = hashlib.sha256(json.dumps(item, sort_keys=True).encode()).hexdigest()
            item["file"] = speaker + "-" + context + ".ogg"
            result.append(item)
    return result


def valid_cache(item, old, output=OUTPUT):
    path = output / item["file"]
    return (old.get("fingerprint") == item["fingerprint"] and path.is_file()
            and old.get("sha256") == sha(path) and path.read_bytes()[:4] == b"OggS")


def render_missing(args, missing, old, output, ledger, rate_args=()):
    if missing:
        if not args.scratch or not args.scratch.is_dir() or not args.model_dir:
            raise SystemExit("Generation requires the explicitly approved disposable environment")
        for name, (size, digest) in FILES.items():
            path = args.model_dir / name
            assert path.stat().st_size == size and sha(path) == digest, "Model checksum mismatch"
        import numpy as np
        import onnxruntime as ort
        from kokoro_onnx import Kokoro
        ort.disable_telemetry_events()
        options = ort.SessionOptions()
        options.intra_op_num_threads = 2; options.inter_op_num_threads = 1; options.log_severity_level = 3
        session = ort.InferenceSession(str(args.model_dir / "kokoro-v1.0.fp16.onnx"), options,
                                      providers=["CPUExecutionProvider"])
        synth = Kokoro.from_session(session, str(args.model_dir / "voices-v1.0.bin"))
        with tempfile.TemporaryDirectory(prefix="ht-review-", dir=args.scratch) as temp:
            for item in missing:
                style = sum(synth.get_voice_style(name) * weight for name, weight in item["voice"].items())
                audio, rate = synth.create(item.get("spoken",item["text"]), voice=style, speed=item["speed"], lang="en-us",
                                           sentence_pause=item["sentence_pause"], clause_pause=item["clause_pause"])
                seconds = len(audio) / rate
                assert np.isfinite(audio).all() and .9 < seconds < 35 and np.max(np.abs(audio)) > .01
                wav = Path(temp) / "current.wav"
                with wave.open(str(wav), "wb") as stream:
                    stream.setnchannels(1); stream.setsampwidth(2); stream.setframerate(rate)
                    stream.writeframes((np.clip(audio, -1, 1) * 32767).astype("<i2").tobytes())
                destination = output / item["file"]
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), "-af",
                                "loudnorm=I=-20:TP=-2:LRA=7", *rate_args, "-c:a", "libvorbis", "-q:a", "3", str(destination)], check=True)
                old[item["file"]] = dict(item, seconds=seconds, sha256=sha(destination))
                ledger.write_text(json.dumps(list(old.values()), indent=2) + "\n")
                print(item["speaker"], item["context"], round(seconds, 2), "seconds", flush=True)
        del synth, session


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--scratch", type=Path)
    parser.add_argument("--model-dir", type=Path)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--validate-only", action="store_true")
    args = parser.parse_args()
    requested = tasks()
    output = args.output
    output.mkdir(parents=True, exist_ok=True)
    ledger = output / "samples.json"
    old = {x["file"]: x for x in json.loads(ledger.read_text())} if ledger.exists() else {}
    missing = [item for item in requested if not valid_cache(item, old.get(item["file"], {}), output)]
    if args.validate_only:
        if missing:
            raise SystemExit(f"{len(missing)} auditions missing or stale")
        print("PASS: 30 current auditions, fingerprints and file hashes")
        return
    render_missing(args, missing, old, output, ledger)
    records = [old[item["file"]] for item in requested]
    ledger.write_text(json.dumps(records, indent=2) + "\n")
    print(f"Generated {len(missing)} changed auditions; reused {30-len(missing)} cached recordings")


if __name__ == "__main__":
    main()
