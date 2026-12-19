"""Check only reviewed, small non-executable audio and their source ledger."""
from pathlib import Path
import hashlib,json
root=Path(__file__).resolve().parents[1]/"assets/audio"
records=json.loads((root/"sources.json").read_text())
seen=set()
for item in records:
    name=item["file"]
    assert Path(name).name==name and name.endswith(".ogg")
    data=(root/name).read_bytes()
    assert data[:4]==b"OggS" and len(data)<500_000
    assert hashlib.sha256(data).hexdigest()==item["sha256"],name
    assert item["license"]=="CC0-1.0" and item["source"] and item["creator"]
    assert name not in seen
    seen.add(name)
assert seen=={p.name for p in root.glob("*.ogg")}
assert sum(p.stat().st_size for p in root.glob("*.ogg"))<2_000_000
print(f"Reviewed audio: {len(seen)} small Ogg assets; source/license/hash checks PASS")
