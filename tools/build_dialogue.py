"""Manual CPU rendering. Normal builds validate the approved recordings offline."""
import argparse
import array
import subprocess
import hashlib
import json
import re
from pathlib import Path

from build_voice_review import ROOT, FILES, render_missing, valid_cache

OUTPUT = ROOT / 'assets/audio/voices'


def read(name):
    return json.loads((ROOT / 'data' / (name + '.json')).read_text(encoding='utf-8'))


def tasks():
    profiles = read('voice_profiles')
    samples = read('voice_performance_samples')
    entries = read('dialogue')
    for actor, record in read('case')['statements'].items():
        entries[actor + '_statement'] = dict(text=record['text'], style='professional')
    assert len(profiles) == 10 and set(profiles) == set(samples)
    assert len(set(item['text'] for item in entries.values())) == len(entries)
    lock = (ROOT / 'tools/voice-requirements.txt').read_text().encode()
    for key, entry in sorted(entries.items()):
        assert re.fullmatch('[a-z0-9_]+', key)
        actor = key.split('_')[0]
        profile = profiles[actor]
        assert abs(sum(profile['voice'].values()) - 1) < .0001
        timing = samples[actor]['delivery'][entry['style']]
        text = entry['text']
        assert '\n' not in text and len(text) <= 255
        spoken = re.sub('^' + actor + ': ', '', text, flags=re.I)
        for label, reading in [('B-17', 'B seventeen'), ('R3', 'R three'), ('Q442', 'Q four four two'), ('T-19', 'T nineteen')]:
            spoken = spoken.replace(label, reading)
        item = dict(speaker=actor, context=key, text=text, spoken=spoken,
                    voice=profile['voice'], speed=round(profile['speed'] * timing['speed'], 4),
                    sentence_pause=timing['sentence_pause'], clause_pause=.1,
                    model=FILES['kokoro-v1.0.fp16.onnx'][1], bank=FILES['voices-v1.0.bin'][1],
                    lock=hashlib.sha256(lock).hexdigest(), codec='mono-24k-vorbis-q3-loudnorm-I-20-TP-2')
        item['fingerprint'] = hashlib.sha256(json.dumps(item, sort_keys=True).encode()).hexdigest()
        item['file'] = key + '.ogg'
        yield item


def caption_track(row):
    """Find natural breaks near the script's punctuation using decoded 10 ms windows."""
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-xerror', '-i', str(OUTPUT / row['file']),
                                   '-ac', '1', '-ar', '8000', '-f', 's16le', '-'])
    pcm = array.array('h', raw)
    assert abs(len(pcm) / 8000 - row['seconds']) < .15 and max(map(abs, pcm)) > 500
    energy = [sum(map(abs, pcm[i:i+80])) / 80 for i in range(0, len(pcm), 80)]
    assert sum(v > 35 for v in energy) > len(energy) * .18
    text = re.sub('^' + row['speaker'] + ': ', '', row['text'], flags=re.I)
    phrases = []
    while len(text) > 100:
        target = min(88, len(text) // 2 if len(text) < 164 else 85)
        choices = [i for i in range(28, 101) if text[i] == ' ' and len(text)-i > 12]
        cut = min(choices, key=lambda i: abs(i-target) - (40 if text[i-1] in '.?!' else 12 if text[i-1] in ',;' else 0))
        phrases.append(text[:cut])
        text = text[cut+1:]
    phrases.append(text)
    # Keep words intact. Prefer silence at the nearest actual phrase boundary.
    weights = [sum(max(3, len(w)) + (3 if w[-1] in '.!?' else 0) for w in p.split()) for p in phrases]
    track = [[0, phrases[0]]]
    for i in range(1, len(phrases)):
        center = round(len(energy) * sum(weights[:i]) / sum(weights))
        candidates = range(max(int(track[-1][0]*100)+90, center-95), min(len(energy)-90, center+95))
        index = min(candidates, key=lambda j: sum(min(120,v) for v in energy[j-4:j+4]) + abs(j-center)*1.8)
        track.append([index / 100, phrases[i]])
    return track


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--scratch', type=Path)
    parser.add_argument('--model-dir', type=Path)
    parser.add_argument('--render', action='store_true')
    args = parser.parse_args()
    requested = list(tasks())
    ledger = OUTPUT / 'manifest.json'
    old = {x['file']: x for x in json.loads(ledger.read_text())} if ledger.exists() else {}
    missing = [x for x in requested if not valid_cache(x, old.get(x['file'], {}), OUTPUT)]
    if args.render and missing:
        OUTPUT.mkdir(exist_ok=True, parents=True)
        render_missing(args, missing, old, OUTPUT, ledger, ('-ar', '24000'))
    if args.render:
        rows = []
        for task in requested:
            item = old[task['file']]
            if 'captions' not in item:
                item['captions'] = caption_track(item)
            rows.append({k: item[k] for k in ('file', 'speaker', 'text', 'seconds', 'fingerprint', 'sha256', 'captions')})
        ledger.write_text(json.dumps(rows, indent=2) + '\n')
    elif missing:
        raise SystemExit('Missing or stale lines: ' + ', '.join(x['context'] for x in missing))
    main_verify(requested, json.loads(ledger.read_text()))


def main_verify(requested, rows):
    assert len(rows) == len(requested)
    assert {x['file'] for x in requested} == {p.name for p in OUTPUT.glob('*.ogg')}
    assert {x['speaker'] for x in rows} == set(read('voice_profiles'))
    for task, row in zip(requested, rows):
        assert all(task[k] == row[k] for k in ('speaker', 'text', 'file'))
        assert valid_cache(task, row, OUTPUT) and .9 < row['seconds'] < 35
        track = row['captions']
        assert track[0][0] == 0 and all(0 <= at < row['seconds'] and len(text) <= 100 for at, text in track)
        assert all(a[0] < b[0] for a, b in zip(track, track[1:]))
        assert ' '.join(text for _, text in track) == re.sub('^' + row['speaker'] + ': ', '', row['text'], flags=re.I)
    print(f"PASS {len(rows)} clips, {sum(r['seconds'] for r in rows):.1f} seconds, ten approved profiles")


if __name__ == '__main__':
    main()
