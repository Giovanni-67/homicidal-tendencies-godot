"""Validate only the selected new data assets, textures and source records."""
import hashlib,json,struct
from pathlib import Path
root=Path(__file__).resolve().parents[1]
folder=root/'assets/props/furniture'
records=json.loads((folder/'manifest.json').read_text())
assert sum(r['bytes'] for r in records)<250_000
assert 'Creative Commons Zero' in (folder/'LICENSE.txt').read_text()
for r in records:
 assert Path(r['file']).name==r['file'] and r['file'].endswith('.glb')
 assert r['source']=='https://kenney.nl/assets/furniture-kit' and r['license']=='CC0-1.0'
 b=(folder/r['file']).read_bytes()
 assert len(b)==r['bytes'] and hashlib.sha256(b).hexdigest()==r['sha256']
 assert b[:4]==b'glTF' and struct.unpack_from('<II',b,4)==(2,len(b))
 n=struct.unpack_from('<I',b,12)[0];g=json.loads(b[20:20+n])
 assert not g.get('extensionsRequired')
 assert all('uri' not in item for key in ['images','buffers'] for item in g.get(key,[]))
 assert set(g.get('extensionsUsed',[]))<={'KHR_materials_unlit'}
 assert all(v.get('byteOffset',0)+v['byteLength']<=len(b)-28-n for v in g['bufferViews'])
for p in (root/'assets/materials/polish').glob('*.png'):
 b=p.read_bytes();assert b[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack_from('>II',b,16)==(256,256)
assert {r['file'] for r in records}=={p.name for p in folder.glob('*.glb')}
print('POLISH SELECTED DATA, LICENSES, HASHES AND TEXTURE BUDGET: PASS')
