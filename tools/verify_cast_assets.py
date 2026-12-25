"""Offline integrity and bounded-format checks for the reviewed primary cast."""
import gzip
import hashlib
import json
import math
import struct
from pathlib import Path, PurePosixPath
ROOT = Path(__file__).resolve().parents[1]
def read_record(record, path):
 data=path.read_bytes()
 assert len(data)==record['bytes'] and hashlib.sha256(data).hexdigest()==record['sha256'],str(path)+' differs from reviewed bytes'
 return data
def accessor(g, index, binary):
 a=g['accessors'][index];view=g['bufferViews'][a['bufferView']]
 width={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
 fmt={5126:'f',5123:'H',5125:'I'}[a['componentType']]
 assert not view.get('byteStride'), 'Authored cast buffers are contiguous'
 offset=view.get('byteOffset',0)+a.get('byteOffset',0)
 return struct.unpack_from('<'+str(a['count']*width)+fmt,binary,offset)

def safe_uri(uri):
 p=PurePosixPath(uri)
 assert not p.is_absolute() and '..' not in p.parts and ':' not in uri and '\\' not in uri
 return p
sources=json.loads((ROOT/'art-source/cast/selected-inputs.json').read_text())
for record in sources['files']:
 p=safe_uri(record['path'])
 assert record['license']=='CC0-1.0'
 assert sources['commit'] in record['url'] and record['url'].startswith('https://raw.githubusercontent.com/abdulrehman043/humanforge/')
 data=read_record(record,ROOT/'art-source/cast/inputs'/str(p))
 assert len(data)<3_000_000
 if str(p).endswith('.gz'):
  with gzip.GzipFile(fileobj=__import__('io').BytesIO(data)) as stream:
   expanded=stream.read(8_000_001)
  assert len(expanded)<=8_000_000
 else:
  assert p.suffix in {'.webp','.json'}
inventory=json.loads((ROOT/'assets/cast/manifest.json').read_text())
roster=json.loads((ROOT/'data/cast.json').read_text())
profiles={p['id']:p for p in json.loads((ROOT/'art-source/cast/profiles.json').read_text())}
assert [r['id'] for r in roster]==['dexter','debra','masuka','doakes','batista','matthews','quinn','rita','lundy','harry'], 'Ten named cast profiles must follow the user reference order, with no LaGuerta'
assert next(r for r in roster if r['id']=='lundy')['story_role']=='investigation_authority'
assert next(r for r in roster if r['id']=='matthews')['story_role']=='department_command'
for profile in profiles.values():
 if 'trouserShoeFit' in profile:
  assert isinstance(profile['trouserShoeFit'],bool)
  if profile['trouserShoeFit']:
   assert profile['outfit']=='male_casualsuit01' and profile['shoes']=='shoes02', 'Cuff fit requires the reviewed garment/shoe pairing'
used=set()
for record in inventory['models']:
 data=read_record(record,ROOT/record['path'])
 assert data[:4]==b'glTF' and struct.unpack_from('<II',data,4)==(2,len(data)) and len(data)<3_000_000
 size=struct.unpack_from('<I',data,12)[0]
 g=json.loads(data[20:20+size]); binary=data[28+size:]
 if record['id'] in ('doakes','masuka'):
  assert not any(m['name'] in ('hair','hat') for m in g['materials']), 'Bald characters must have no scalp hair geometry'
 assert not g.get('extensionsUsed') and len(g['buffers'])==1 and 'uri' not in g['buffers'][0]
 assert len(g['skins'])==1 and len(g['skins'][0]['joints'])==52
 assert {a['name'] for a in g['animations']}=={'Idle','Walk','Work','Review','Talk'}
 for view in g['bufferViews']:
  assert view.get('byteOffset',0)+view['byteLength']<=len(binary)
 blink_count=0
 for mesh in g['meshes']:
  for p in mesh['primitives']:
   assert {'POSITION','NORMAL','TEXCOORD_0','JOINTS_0','WEIGHTS_0'}<=p['attributes'].keys()
   assert g['accessors'][p['attributes']['POSITION']]['count']<65536
   attrs=p['attributes'];count=g['accessors'][attrs['POSITION']]['count']
   positions=accessor(g,attrs['POSITION'],binary)
   weights=accessor(g,attrs['WEIGHTS_0'],binary)
   joints=accessor(g,attrs['JOINTS_0'],binary)
   indices=accessor(g,p['indices'],binary)
   assert all(math.isfinite(v) for v in positions)
   assert len(weights)==len(joints)==count*4
   assert all(math.isfinite(v) and v>=0 for v in weights)
   assert all(abs(sum(weights[i:i+4])-1)<.001 for i in range(0,len(weights),4))
   assert all(0<=v<52 for v in joints) and all(0<=v<count for v in indices)
   if p.get('targets'):
    assert profiles[record['id']].get('blinkTarget') and mesh['name']=='skin'
    assert mesh['weights']==[0] and mesh['extras']['targetNames']==['Blink'] and len(p['targets'])==1
    target=p['targets'][0]
    assert set(target)=={'POSITION','NORMAL'}
    for semantic in target:
     meta=g['accessors'][target[semantic]]
     assert meta['type']=='VEC3' and meta['componentType']==5126 and meta['count']==count
     assert all(math.isfinite(v) for v in accessor(g,target[semantic],binary))
    offsets=accessor(g,target['POSITION'],binary)
    affected=[i for i in range(count) if math.hypot(*offsets[i*3:i*3+3])>1e-7]
    assert affected and all(math.hypot(*offsets[i*3:i*3+3])<=.015 and positions[i*3+1]>=record['height']*.9 and abs(positions[i*3])<=.10 for i in affected)
    blink_count+=1
   else:
    assert not mesh.get('weights') and not mesh.get('extras',{}).get('targetNames')
 assert blink_count==int(bool(profiles[record['id']].get('blinkTarget')))

 for animation in g['animations']:
  assert all(c['target']['path']!='weights' for c in animation['channels']), 'Runtime blink is independent of the existing skeletal clips'
  for sampler in animation['samplers']:
   a=g['accessors'][sampler['input']]
   assert a['type']=='SCALAR' and a['min']==[0] and a['max'][0]>0
 for image in g['images']:
  uri=safe_uri(image['uri']);assert uri.suffix=='.png'
  name='assets/cast/'+str(uri);used.add(name)
  assert g['extras']['textureHashes'][str(uri)]==hashlib.sha256((ROOT/name).read_bytes()).hexdigest()
for record in inventory['textures']:
 data=read_record(record,ROOT/record['path'])
 assert data[:8]==b'\x89PNG\r\n\x1a\n'
 w,h=struct.unpack_from('>II',data,16);assert 0<w<=1024 and 0<h<=1024
assert used=={r['path'] for r in inventory['textures']}
assert used=={p.relative_to(ROOT).as_posix() for p in (ROOT/'assets/cast/textures').glob('*.png')},'Unused textures should stay in source-only archive'
assert sum(r['bytes'] for r in inventory['models']+inventory['textures'])<45_000_000
print('CAST SOURCE HASHES, SAFE REFERENCES, RIG, ANIMATION, TEXTURES AND SIZE: PASS')
