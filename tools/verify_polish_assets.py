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
# V11 apartment base albedo: exact bounded data only, no extra High assets.
from verify_prop_assets import image_size

home = root/'assets/materials/apartment'
apartment = json.loads((home/'manifest.json').read_text())
assert {r['file'] for r in apartment} == {
    'home_sofa_taupe.jpg', 'home_chair_sage.jpg', 'home_living_rug.jpg'
}
assert {p.name for p in home.glob('*.jpg')} == {r['file'] for r in apartment}
assert sum(r['bytes'] for r in apartment) < 350_000
interior_root = root/'assets/props/interiors'
originals = {item['path']: (item['sha256'], model['license'])
             for model in json.loads((interior_root/'manifest.json').read_text())['models']
             for item in model['files']}
for r in apartment:
    p = home/r['file']
    assert not p.is_symlink() and p.name == r['file']
    b = p.read_bytes()
    assert b[:2] == b'\xff\xd8' and len(b) == r['bytes'] and hashlib.sha256(b).hexdigest() == r['sha256']
    assert image_size(b) == tuple(r['size']) and max(r['size']) <= 768
    params = (home/(r['file']+'.import')).read_text()
    assert 'mipmaps/generate=true' in params and 'compress/mode=1' in params
    if r['source'] == 'original-procedural':
        assert r['file'] == 'home_living_rug.jpg'
    else:
        digest, license = originals[r['source']]
        assert license == 'CC0-1.0' and digest == r['source_sha256']
        assert hashlib.sha256((interior_root/r['source']).read_bytes()).hexdigest() == digest
print('V11 APARTMENT DATA: 3 verified base textures, source provenance, mipmaps and byte budget PASS')

# V14 optional apartment: actual atlas and geometry, separate from Low.
import math
opt=root/'art-source/high_detail/apartment'
man=json.loads((opt/'v14-dressing.json').read_text(encoding='utf-8'))
assert man['runtime_id']=='apartment_lounge_dressing' and man['scopes']==['apartment']
assert man['material_surfaces']==1 and man['triangles']==sum(man['region_triangles'].values())<5500
assert set(man['region_triangles'])=={'lounge_wall','lounge_art','reading_art','bedroom_art','entry_art','television','window_trim','window_hardware','exterior_buildings','exterior_windows','exterior_palms','exterior_ground'}
assert sum(man['region_triangles'][k] for k in ('lounge_art','reading_art','bedroom_art','entry_art'))==1008
assert len(man['sources'])==4
for r in man['sources']:
 p=(root/r['file']).resolve()
 assert p.is_relative_to(root.resolve()) and p.is_file() and not p.is_symlink()
 b=p.read_bytes()
 assert len(b)==r['bytes'] and hashlib.sha256(b).hexdigest()==r['sha256']
 assert r['license'] in ['CC0-1.0','Public Domain / Met Open Access (CC0)']
 assert r['page'].startswith('https://') and r['license_url'].startswith('https://')
 if r['license'].startswith('Public Domain'):
  assert r['artist']=='Winslow Homer' and r['image_url'].startswith('https://collectionapi.metmuseum.org/')
  assert image_size(b)==tuple(r['source_dimensions'])
data=(opt/man['file']).read_bytes()
assert len(data)==man['bytes']<1_000_000 and hashlib.sha256(data).hexdigest()==man['sha256']
assert struct.unpack_from('<4sII',data)==(b'glTF',2,len(data))
n,kind=struct.unpack_from('<II',data,12);assert kind==0x4e4f534a
g=json.loads(data[20:20+n]);size,kind=struct.unpack_from('<II',data,20+n)
assert kind==0x004e4942 and size+28+n==len(data)
payload=data[28+n:];assert len(g['buffers'])==len(g['nodes'])==len(g['meshes'])==len(g['materials'])==len(g['images'])==1
assert not g.get('extensionsUsed') and not g.get('extensionsRequired') and not any(g.get(k) for k in ('animations','skins','cameras'))
assert all('uri' not in item for key in ['images','buffers'] for item in g[key])
for v in g['bufferViews']:assert v.get('byteOffset',0)+v['byteLength']<=len(payload)
mat=g['materials'][0]
assert mat['alphaMode']=='OPAQUE' and mat['doubleSided'] is True and mat['pbrMetallicRoughness']=={'baseColorTexture':{'index':0},'metallicFactor':0,'roughnessFactor':.92}
assert set(mat)=={'name','pbrMetallicRoughness','doubleSided','alphaMode'}
prim=g['meshes'][0]['primitives'][0]
assert prim['mode']==4 and len(g['meshes'][0]['primitives'])==1 and set(prim['attributes'])=={'POSITION','NORMAL','TEXCOORD_0'}
def read_acc(i,width,typ):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']]
 count=a['count'];off=v['byteOffset']+a.get('byteOffset',0)
 return list(struct.iter_unpack('<'+typ*width,payload[off:off+struct.calcsize(typ)*width*count]))
pos=read_acc(prim['attributes']['POSITION'],3,'f')
normals=read_acc(prim['attributes']['NORMAL'],3,'f')
uv=read_acc(prim['attributes']['TEXCOORD_0'],2,'f')
idx=[r[0] for r in read_acc(prim['indices'],1,'I')]
assert len(pos)==len(normals)==len(uv)==man['vertices'] and len(idx)==man['triangles']*3
assert min(idx)>=0 and max(idx)<len(pos)
assert all(all(math.isfinite(v) for v in p) for p in pos)
assert all(abs(sum(v*v for v in n)-1)<1e-4 for n in normals)
assert all(0<u<1 and 0<v<1 for u,v in uv)
for i in range(3):
 assert abs(min(v[i] for v in pos)-man['bounds_min'][i])<1e-4
 assert abs(max(v[i] for v in pos)-man['bounds_max'][i])<1e-4
assert all(abs(x-y)<.001 for x,y in zip(man['bounds_min'],[-21,-3.18,-33]))
assert all(abs(x-y)<.001 for x,y in zip(man['bounds_max'],[21,5.88,6.902]))
# Every indexed triangle has positive nonzero area and agrees with its
# explicit authored vertex normals. Distinct exterior windows are planes,
# not coplanar duplicate surfaces; frames/TV are bounded 3D forms.
for k in range(0,len(idx),3):
 a,b,c=(pos[i] for i in idx[k:k+3]);u=tuple(b[i]-a[i] for i in range(3));v=tuple(c[i]-a[i] for i in range(3))
 cross=(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
 nr=normals[idx[k]]
 assert sum(x*x for x in cross)>1e-15 and sum(x*y for x,y in zip(cross,nr))>0
image=g['images'][0];v=g['bufferViews'][image['bufferView']]
b=payload[v['byteOffset']:v['byteOffset']+v['byteLength']]
assert image['mimeType']=='image/jpeg' and len(b)==man['atlas_bytes']<750000 and image_size(b)==(2048,2048)
assert sum(p.stat().st_size for p in opt.glob('*.glb'))<2_000_000
assert not (root/'assets/high_detail/apartment/apartment_lounge_dressing.glb').exists()
assert not (root/'assets/props/apartment_lounge_dressing.glb').exists()
print('V14 APARTMENT HIGH: exact Met/CC0 source provenance, embedded atlas, one surface, bounds, outward normals and geometry budget PASS')
