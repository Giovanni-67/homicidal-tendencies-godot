"""Build a standalone local review page; no web dependencies or accounts."""
import hashlib
import json
from pathlib import Path
from build_voice_review import ROOT, OUTPUT, CONTEXTS, tasks, valid_cache

def main():
    profiles = json.loads((ROOT / "data/voice_profiles.json").read_text())
    directions = json.loads((ROOT / "data/voice_performance_samples.json").read_text())
    records = {item["file"]: item for item in json.loads((OUTPUT / "samples.json").read_text())}
    requested = tasks()
    assert len(requested) == 30 and all(valid_cache(item, records[item["file"]]) for item in requested)
    characters = []
    for speaker, direction in directions.items():
        samples = [dict(context=context, label={"ordinary":"Ordinary conversation", "emotional":"Emotional / private", "professional":"Professional / practical"}[context],
                        text=direction[context], file=speaker+"-"+context+".ogg") for context in CONTEXTS]
        hashes = [records[sample["file"]]["fingerprint"] for sample in samples]
        fingerprint = hashlib.sha256("|".join(hashes).encode()).hexdigest()
        retained = "Earlier voice choice retained" if speaker in ["dexter","harry","lundy"] else "Candidate voice — awaiting review"
        characters.append(dict(id=speaker, name=direction["name"], direction=direction["direction"], limitation=direction["limitation"],
                               casting=retained, fingerprint=fingerprint, samples=samples))
    payload = json.dumps(dict(revision="character-review-v1",characters=characters),ensure_ascii=True).replace("<","\\u003c")
    template = (ROOT / "tools/voice_gallery_template.html").read_text(encoding="utf-8")
    assert template.count("__REVIEW_DATA__") == 1
    (OUTPUT / "index.html").write_text(template.replace("__REVIEW_DATA__", payload),encoding="utf-8")
    print("Built local gallery: 10 characters, 30 players, independent persistent decisions")

if __name__ == "__main__": main()
