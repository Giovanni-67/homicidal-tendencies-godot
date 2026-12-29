#!/usr/bin/env python3
"""Offline verification of high-only authored foliage against pinned provenance."""
import argparse
import hashlib
import json
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / 'art-source/high_detail/wetland'
BUDGETS = {
    'tree_oak_soft': (5000, 3),
    'plant_bushDetailed': (700, 2),
    'tree_palmDetailedTall': (5000, 2),
}
MAX_BYTES = 6_000_000


def verify_file(path, size, sha256):
    data = path.read_bytes()
    assert len(data) == size, f'Unexpected size: {path.name}'
    assert hashlib.sha256(data).hexdigest() == sha256, f'Unexpected SHA256: {path.name}'
    return data


def verify_glb(data, spec):
    magic, version, length = struct.unpack_from('<4sII', data)
    assert (magic, version, length) == (b'glTF', 2, len(data))
    size, kind = struct.unpack_from('<II', data, 12)
    assert kind == 0x4E4F534A
    model = json.loads(data[20:20 + size])
    bin_size, bin_kind = struct.unpack_from('<II', data, 20 + size)
    assert bin_kind == 0x004E4942 and 28 + size + bin_size == len(data)
    assert not model.get('extensionsRequired'), 'No mandatory custom runtime decode'
    assert len(model['buffers']) == 1 and 'uri' not in model['buffers'][0]
    assert model['buffers'][0]['byteLength'] <= bin_size
    assert all('uri' not in image and 'bufferView' in image for image in model['images'])
    assert not any(model.get(key) for key in ('animations', 'skins', 'cameras'))
    assert len(model['meshes']) == len(model['nodes']) == 1
    assert model['nodes'][0].get('mesh') == 0
    assert not any(key in model['nodes'][0] for key in ('translation','rotation','scale','matrix'))
    assert 'KHR_lights_punctual' not in model.get('extensionsUsed', [])
    primitives = model['meshes'][0]['primitives']
    triangles = 0
    mins, maxes = [], []
    for primitive in primitives:
        assert primitive.get('mode', 4) == 4
        count = model['accessors'][primitive['indices']]['count']
        assert count % 3 == 0
        triangles += count // 3
        accessor = model['accessors'][primitive['attributes']['POSITION']]
        mins.append(accessor['min'])
        maxes.append(accessor['max'])
        assert primitive['material'] < len(model['materials'])
    tri_budget, surfaces_budget = BUDGETS[spec['runtime_id']]
    assert triangles == spec['triangles'] <= tri_budget
    assert len(primitives) == len(model['materials']) == spec['material_surfaces'] <= surfaces_budget
    assert all(m.get('alphaMode', 'OPAQUE') in ('OPAQUE', 'MASK') for m in model['materials'])
    assert sum(m.get('alphaMode') == 'MASK' for m in model['materials']) == spec['alpha_mask_surfaces']
    assert abs(min(p[1] for p in mins)) < .002
    assert abs(max(p[1] for p in maxes) - 1.0) < .002
    print(f"{spec['runtime_id']}: {triangles} triangles, {len(primitives)} surfaces, {len(data)} bytes")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path, default=ASSETS, help='Optional independently rebuilt GLBs directory')
    parser.add_argument('--source', type=Path, help='Verify exact original input files too, if stored locally')
    args = parser.parse_args()
    prov = json.loads((ASSETS / 'provenance.json').read_text(encoding='utf-8'))
    assets = prov['assets']
    assert set(BUDGETS) == {a['runtime_id'] for a in assets}
    assert {p.name for p in args.directory.glob('*.glb')} == {a['file'] for a in assets}
    total = 0
    for spec in assets:
        assert spec['source_license'] == 'CC0-1.0'
        assert spec['source_url'].startswith('https://')
        assert spec['source_license_url'].startswith('https://')
        assert spec['source_credit'] and spec['source_files'] and spec['adaptation']
        data = verify_file(args.directory / spec['file'], spec['bytes'], spec['sha256'])
        verify_glb(data, spec)
        total += len(data)
        for source in spec['source_files']:
            assert source['url'].startswith('https://')
            assert len(source['sha256']) == 64
            if args.source:
                path = (args.source / source['path']).resolve()
                assert path.is_relative_to(args.source.resolve())
                verify_file(path, source['size'], source['sha256'])
    assert total == prov['asset_total_bytes'] <= MAX_BYTES
    print(f'OPTIONAL FOLIAGE PASS: {total:,} bytes, no external dependencies')


if __name__ == '__main__':
    main()
