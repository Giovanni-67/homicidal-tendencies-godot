"""Check authored fictional evidence; no downloads, scripts or external images."""
import hashlib
import json
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(__file__).resolve().parents[1] / 'assets/forensics'
manifest = json.loads((root / 'manifest.json').read_text())
assert manifest['creator'] == 'Homicidal Tendencies project'
assert len(manifest['files']) == 4
for item in manifest['files']:
    assert item['file'] == Path(item['file']).name and item['file'].endswith('.svg')
    data = (root / item['file']).read_bytes()
    assert len(data) == item['bytes'] and hashlib.sha256(data).hexdigest() == item['sha256']
    assert len(data) < 50_000
    for node in ET.fromstring(data).iter():
        assert node.tag.split('}')[-1] in {'svg', 'g', 'rect', 'path'}
        assert not any('href' in name or name.startswith('on') for name in node.attrib)
assert {x['file'] for x in manifest['files']} == {p.name for p in root.glob('*.svg')}
print('Authored fictional forensic imagery: hashes, bounded SVG paths and no external references PASS')
