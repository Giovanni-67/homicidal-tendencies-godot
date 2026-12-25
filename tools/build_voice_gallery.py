"""Build a standalone local review page; no web dependencies or accounts."""
import hashlib
import json
import argparse
from pathlib import Path
from build_voice_review import ROOT, OUTPUT, CONTEXTS, tasks, valid_cache

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--prior-review", type=Path)
    args = parser.parse_args()
    output = args.output
    prior = {}
    if args.prior_review:
        review = json.loads(args.prior_review.read_text(encoding="utf-8-sig"))
        assert review["gallery"] == "character-review-v1"
        prior = {item["character"]: item for item in review["choices"]}
    directions = json.loads((ROOT / "data/voice_performance_samples.json").read_text())
    records = {item["file"]: item for item in json.loads((output / "samples.json").read_text())}
    requested = tasks()
    assert len(requested) == 30 and all(valid_cache(item, records[item["file"]], output) for item in requested)
    characters = []
    for speaker, direction in directions.items():
        samples = [dict(context=context, label={"ordinary":"Ordinary conversation", "emotional":"Emotional / private", "professional":"Professional / practical"}[context],
                        text=direction[context], file=speaker+"-"+context+".ogg") for context in CONTEXTS]
        hashes = [records[sample["file"]]["fingerprint"] for sample in samples]
        fingerprint = hashlib.sha256("|".join(hashes).encode()).hexdigest()
        retained = "Earlier voice choice retained" if speaker in ["dexter","harry","lundy"] else "Candidate voice — awaiting review"
        initial = dict(fingerprint=fingerprint, decision="pending", note="")
        decision = prior.get(speaker, {})
        if decision.get("decision") == "approved" and decision.get("fingerprint") == fingerprint:
            initial["decision"] = "approved"
            retained = "Approved in your previous review — recording unchanged"
        elif prior:
            retained = "Approved voice retained; writing revised" if speaker == "dexter" else "Voice revised from your feedback"
        characters.append(dict(id=speaker, name=direction["name"], direction=direction["direction"], limitation=direction["limitation"],
                               casting=retained, fingerprint=fingerprint, samples=samples, initialReview=initial,
                               approvalLabel="Approve writing" if prior and speaker == "dexter" else "Approve voice"))
    approved = sum(c["initialReview"]["decision"] == "approved" for c in characters)
    intro = ("Your six approved characters are carried forward unchanged. Review the updated Dexter writing and the new Batista, Masuka and Quinn voices. Each has three short performances." if prior else
             "Listen to three short performances for each character, then approve that voice or note what needs changing. Lundy's voice and your Dexter/Harry swap are retained as the starting choices. None of these new reviews is pre-approved.")
    if prior: assert approved == 6, "Approvals must match all six unchanged character fingerprints"
    payload = json.dumps(dict(revision=output.name,characters=characters,intro=intro,defaultFilter="pending" if prior else "all"),ensure_ascii=True).replace("<","\\u003c")
    template = (ROOT / "tools/voice_gallery_template.html").read_text(encoding="utf-8")
    assert template.count("__REVIEW_DATA__") == 1
    (output / "index.html").write_text(template.replace("__REVIEW_DATA__", payload),encoding="utf-8")
    print(f"Built local gallery: 10 characters, 30 players; {approved} verified prior approvals")

if __name__ == "__main__": main()
