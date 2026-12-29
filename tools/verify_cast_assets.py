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

# The additional quiet jury silhouettes use four small original posed CC0
# profiles, local resident textures only. No downloaded scene/rig/script.
jury=json.loads((ROOT/'art-source/cast/court-jurors-v16-provenance.json').read_text())
assert jury['schema']==1 and jury['license']=='CC0-1.0' and jury['scope']=='courtroom'
for key,source_file in [('source_catalog_sha256_lf','selected-inputs.json'),('profiles_sha256_lf','court-jurors-v16.json')]:
 assert hashlib.sha256((ROOT/'art-source/cast'/source_file).read_bytes().replace(b'\r\n',b'\n')).hexdigest()==jury[key]
assert len(jury['original_models'])==7
for record in jury['original_models']:
 read_record(record,ROOT/record['path'])
expected={'JurorOlive','JurorCharcoal','JurorOchre','JurorIndigo'}
assert {r['id'] for r in jury['models']}==expected and len(jury['models'])==len(expected)
assert {p.stem for p in (ROOT/'assets/court-extras').glob('Juror*.glb')}==expected
assert len({r['sha256'] for r in jury['models']})==4
texture_inventory={r['path']:r for r in inventory['textures']}
totals=dict(bytes=0,triangles=0,surfaces=0)
for record in jury['models']:
 assert record['path']=='assets/court-extras/'+record['id']+'.glb'
 blob=read_record(record,ROOT/record['path'])
 assert blob[:4]==b'glTF' and struct.unpack_from('<II',blob,4)==(2,len(blob))
 size=struct.unpack_from('<I',blob,12)[0];g=json.loads(blob[20:20+size]);binary=blob[28+size:]
 assert len(g['buffers'])==1 and 'uri' not in g['buffers'][0] and g['buffers'][0]['byteLength']<=len(binary)
 assert len(g['nodes'])==1 and len(g['meshes'])==1 and g['nodes'][0].get('mesh')==0
 assert not any(k in g for k in ('skins','animations','extensionsUsed','extensionsRequired','cameras'))
 assert not any('weights' in m for m in g['meshes'])
 assert not any(k in g['nodes'][0] for k in ('skin','children','camera','extensions'))
 paths=[]
 for image in g['images']:
  uri=PurePosixPath(image['uri'])
  assert uri.parts==('..','cast','textures',uri.name) and uri.suffix=='.png' and ':' not in uri.name and '\\' not in uri.name
  paths.append('assets/cast/textures/'+uri.name)
 assert set(paths)=={r['path'] for r in record['reused_textures']}
 for tex in record['reused_textures']:
  assert tex['path'] in texture_inventory
  assert tex['sha256']==texture_inventory[tex['path']]['sha256'] and tex['bytes']==texture_inventory[tex['path']]['bytes']
  read_record(tex,ROOT/tex['path'])
 tris=0;primitives=g['meshes'][0]['primitives']
 for primitive in primitives:
  assert set(primitive['attributes'])=={'POSITION','NORMAL','TEXCOORD_0'} and not primitive.get('targets')
  vert=g['accessors'][primitive['attributes']['POSITION']]
  indices=accessor(g,primitive['indices'],binary)
  assert len(indices)%3==0 and max(indices)<vert['count'] and primitive.get('mode',4)==4
  tris+=len(indices)//3
 assert tris==record['triangles'] and len(primitives)==record['surfaces'] and tris<=7000 and len(primitives)<=7
 totals['bytes']+=len(blob);totals['triangles']+=tris;totals['surfaces']+=len(primitives)
assert totals=={'bytes':jury['total_model_bytes'],'triangles':jury['total_triangles'],'surfaces':jury['total_surfaces']}
assert totals['bytes']<=1_000_000 and totals['triangles']<=25_000 and totals['surfaces']<=28
print('COURT JURY ORIGINAL PROFILES, FOUR STATIC MESHES, RESIDENT TEXTURES, HASHES AND BUDGETS: PASS',totals)
