"""Inspect the bounded, individually reviewed CC0 interior collection."""
import hashlib
import json
from pathlib import Path
from verify_prop_assets import inspect_model

ROOT = Path(__file__).resolve().parents[1] / 'assets/props/interiors'
manifest = json.loads((ROOT / 'manifest.json').read_text())
expected = {'manifest.json', 'LICENSE.txt'}
total = 0
for model in manifest['models']:
    assert model['license'] == 'CC0-1.0' and model['creator']
    assert model['source'] == 'https://polyhaven.com/a/' + model['id']
    for item in model['files']:
        path = ROOT / item['path']
        assert path.resolve().is_relative_to(ROOT.resolve()) and not path.is_symlink()
        assert path.suffix in {'.gltf', '.bin', '.jpg', '.png'}
        assert item['url'].startswith('https://dl.polyhaven.org/file/ph-assets/')
        data = path.read_bytes()
        assert len(data) == item['bytes'] and hashlib.sha256(data).hexdigest() == item['sha256']
        total += len(data)
        expected.add(item['path'])
    # The cabinet includes ordinary glTF transform tracks for its sliding doors.
    # They are data, never autoplayed or used as game scripts.
    inspect_model(ROOT / model['id'] / (model['id'] + '_' + model['resolution'] + '.gltf'), 2048,
                  allow_transform_animation=model['id'] == 'modern_wooden_cabinet')
actual = {p.relative_to(ROOT).as_posix() for p in ROOT.rglob('*') if p.is_file() and not p.name.endswith(('.import', '.uid'))}
assert actual == expected, 'Unrecorded content in interior asset directory'
assert total < 50_000_000
print(f'Interior assets: {len(manifest["models"])} models, {total:,} bytes; sources, hashes, references and 2K limit PASS')
