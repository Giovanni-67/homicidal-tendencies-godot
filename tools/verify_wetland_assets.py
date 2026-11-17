"""Bounded data-only checks of the specifically selected wetland assets."""
import hashlib
import json
import struct
from pathlib import Path

root = Path(__file__).resolve().parents[1] / 'assets/wetland'
records = json.loads((root / 'manifest.json').read_text())
assert sum(r['bytes'] for r in records) < 2_000_000
for record in records:
    assert record['license'] == 'CC0-1.0' and record['source'].startswith('https://')
    path = root / record['file']
    assert path.parent == root and path.suffix in {'.glb', '.wav', '.mp3'}
    data = path.read_bytes()
    assert len(data) == record['bytes'] and hashlib.sha256(data).hexdigest() == record['sha256']
    if path.suffix == '.glb':
        magic, version, size = struct.unpack_from('<4sII', data)
        assert magic == b'glTF' and version == 2 and size == len(data)
        length, kind = struct.unpack_from('<II', data, 12)
        assert kind == 0x4e4f534a
        model = json.loads(data[20:20 + length])
        assert not model.get('extensionsRequired')
        for resource in model.get('buffers', []) + model.get('images', []):
            assert 'uri' not in resource or resource['uri'].startswith('data:')
    elif path.suffix == '.wav':
        assert data[:4] == b'RIFF' and data[8:12] == b'WAVE'
    else:
        assert data[:3] == b'ID3' or data[0] == 255
print(f'WETLAND ASSETS PASS: {len(records)} selected files, {sum(r["bytes"] for r in records):,} bytes')
