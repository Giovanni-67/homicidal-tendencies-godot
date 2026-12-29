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

# Original generated terrain data, independent of downloaded CC0 assets above.
# Exact hashes, dimensions, encoding and tiny aggregate budget are checked in
# the ordinary offline asset gate; the native terrain test checks depth samples.
terrain = root / "terrain-v10"
manifest = json.loads((terrain / "manifest.json").read_text(encoding="utf8"))
assert manifest["schema"] == 1
assert manifest["base_geometry_sha"] == "1e074c725d284c64995d0f5b26828bf6da4aa534"
assert manifest["method"] == "tools/build_marsh_terrain.py"
assert all(url.startswith("https://www.nps.gov/") for url in manifest["reference_only"])
expected = {"marsh_fields.png": (256,256,2), "marsh_depth.png": (224,288,0), "marsh_clouds.png": (512,256,0)}
assert set(expected) == {r["file"] for r in manifest["assets"]}
total = 0
for record in manifest["assets"]:
    assert record["license"] == "CC0-1.0" and record["origin"].startswith("original deterministic")
    path = terrain / record["file"]
    assert path.parent == terrain
    data = path.read_bytes()
    assert data.startswith(b"\x89PNG\r\n\x1a\n") and data[12:16] == b"IHDR"
    width,height,bits,kind = struct.unpack_from(">IIBB",data,16)
    assert (width,height,kind) == expected[path.name] and bits == 8
    assert [width,height] == record["size"]
    assert len(data) == record["bytes"] and hashlib.sha256(data).hexdigest() == record["sha256"]
    total += len(data)
assert total == manifest["total_bytes"] <= 250_000
print(f"MARSH TERRAIN DATA PASS: {len(expected)} original maps, {total:,} bytes")
