# Offline provenance/profile gate for the shared compact Mile Nine vegetation.
# No optional pack, browser, downloads or unverified external resources.
import hashlib, json, math, struct
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'assets/wetland/foliage-v10'
HIGH=ROOT/'art-source/high_detail/wetland'
EXPECTED={
 'cypress_low':('tree_oak_soft',1550,2), 'palm_low':('tree_palmDetailedTall',1100,2),
 'fern_low':('plant_bushDetailed',350,2),'marsh_grass':(None,120,1),
 'marsh_reeds':(None,168,1),'distant_cypress_cards':('tree_oak_soft',6,1),
}

def sha(data):return hashlib.sha256(data).hexdigest()

def analyze(path):
 data=path.read_bytes();magic,version,total=struct.unpack_from('<4sII',data,0)
 assert magic==b'glTF' and version==2 and total==len(data),path
 length,kind=struct.unpack_from('<II',data,12);assert kind==0x4e4f534a,path
 doc=json.loads(data[20:20+length]);assert not any(doc.get(k) for k in ('animations','skins','cameras')) and not any('uri' in r for k in ('images','buffers') for r in doc.get(k,[])),path
 assert all('bufferView' in im for im in doc.get('images',[])),path
 # Godot extracts embedded PNGs when importing GLB. These loose build
 # inputs must be byte-identical, never untracked or substituted textures.
 bin_size,bin_kind=struct.unpack_from('<II',data,20+length);assert bin_kind==0x004e4942 and 28+length+bin_size==len(data),path
 binary=data[28+length:];textures={}
 for image in doc.get('images',[]):
  assert image['mimeType']=='image/png',path
  view=doc['bufferViews'][image['bufferView']];offset=view.get('byteOffset',0)
  embedded=binary[offset:offset+view['byteLength']]
  name=path.stem+'_'+image['name']+'.png'
  assert (path.parent/name).read_bytes()==embedded,(path,name)
  textures[name]={'bytes':len(embedded),'sha256':sha(embedded)}
 tris=0;surfaces=0;b=[]
 for mesh in doc.get('meshes',[]):
  for part in mesh['primitives']:
   assert part.get('mode',4)==4 and 'indices' in part,path
   index=doc['accessors'][part['indices']];assert index['count']%3==0,path
   tris+=index['count']//3;surfaces+=1
   pos=doc['accessors'][part['attributes']['POSITION']];b.append((pos['min'],pos['max']))
 assert tris>0 and surfaces>0 and len(doc.get('materials',[]))==surfaces,path
 assert all(m.get('alphaMode','OPAQUE') in ('OPAQUE','MASK') and 'normalTexture' not in m for m in doc['materials']),path
 # A real grounded source, not padded/raised silhouette or hidden collision.
 lo=[min(x[0][i] for x in b) for i in range(3)];hi=[max(x[1][i] for x in b) for i in range(3)]
 assert all(math.isfinite(n) for n in lo+hi) and abs(lo[1])<=.001 and .65<hi[1]<=1.02,path
 assert all('camera' not in n and 'skin' not in n and 'extensions' not in n for n in doc.get('nodes',[])),path
 return dict(bytes=len(data),sha256=sha(data),triangles=tris,material_surfaces=surfaces,alpha_mask_surfaces=sum(m.get('alphaMode')=='MASK' for m in doc['materials']),bounds_gltf_yup=[lo,hi],extracted_pngs=textures)

def main():
 manifest=json.loads((BASE/'provenance.json').read_text(encoding='utf-8'))
 upstream={row['runtime_id']:row for row in json.loads((HIGH/'provenance.json').read_text(encoding='utf-8'))['assets']}
 assert manifest['schema']==1 and set(x['id'] for x in manifest['assets'])==set(EXPECTED)
 assert {p.stem for p in BASE.glob('*.glb')}==set(EXPECTED)
 total=0;texture_total=0;texture_names=set()
 for row in manifest['assets']:
  name=row['id'];origin,limit,surf=EXPECTED[name];assert row['source_runtime_id']==origin
  actual=analyze(BASE/(name+'.glb'));assert all(row[k]==v for k,v in actual.items()),name
  assert actual['triangles']<=limit and actual['material_surfaces']==surf,name
  assert actual['alpha_mask_surfaces']==({'cypress_low':1,'fern_low':1,'distant_cypress_cards':1}.get(name,0)),name
  if origin:
   src=upstream[origin];assert src['source_license']=='CC0-1.0' and src['sha256']==sha((HIGH/src['file']).read_bytes())==row['source_sha256'],name
   assert src['source_url']==row['source_url'] and src['source_credit']==row['source_credit'] and row['source_license']=='CC0-1.0',name
  else:assert row['source_license']=='original project art' and row['source_sha256'] is None and row['source_url'] is None,name
  total+=actual['bytes'];texture_total+=sum(t['bytes'] for t in actual['extracted_pngs'].values());texture_names.update(actual['extracted_pngs'])
  print(name,actual['triangles'],'triangles,',actual['material_surfaces'],'surfaces,',actual['bytes'],'bytes')
 assert total==manifest['asset_total_bytes']<=800000,total
 assert texture_names=={p.name for p in BASE.glob('*.png')} and texture_total==manifest['extracted_png_total_bytes']<=500000,texture_total
 print('MARSH FOLIAGE: source provenance, embedded color-only materials, grounded bounds, optional-free raw assets and budget PASS;',total,'bytes')
if __name__=='__main__':main()
