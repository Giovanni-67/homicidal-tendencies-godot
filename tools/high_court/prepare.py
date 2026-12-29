"""Build and verify the two opt-in courtroom character sources.

No network or Low rewrites. With existing THREE_MODULE_PATH:
  node tools/build_cast.mjs --court-high-pilot
  python tools/high_court/prepare.py --write
  python tools/high_court/prepare.py --verify
Pillow is needed only for explicit image embedding; use the existing local installation.
"""
import argparse, hashlib, io, json, pathlib, struct
ROOT=pathlib.Path(__file__).resolve().parents[2]
RAW=ROOT/'.playtest/high-court-authoring/raw'
OUT=ROOT/'art-source/high_detail/courtroom'
PROVENANCE=OUT/'provenance.json'
SPECS={'judge_high':('Judge',25000,8,5),'gallery_observer_high':('GalleryObserver2',17000,9,7)}
V11_SHA={'judge_high':'540d7187ea31537cebd9262f136342a63c15d8885a6d9bfeb865429773a97868','gallery_observer_high':'9409fc7be996d7b1be8c2e02806b6e2c1d02b184c9e717af8032bbb89c0c0b62'}
sha=lambda b:hashlib.sha256(b).hexdigest()
def gltf(data):
 magic,version,size=struct.unpack_from('<4sII',data);assert (magic,version,size)==(b'glTF',2,len(data))
 jl,kind=struct.unpack_from('<I4s',data,12);assert kind==b'JSON'
 doc=json.loads(data[20:20+jl]);off=20+jl;ln,kind=struct.unpack_from('<I4s',data,off);assert kind==b'BIN\0' and len(doc['buffers'])==1 and ln>=doc['buffers'][0]['byteLength']
 return doc,data[off+8:off+8+doc['buffers'][0]['byteLength']]
def geometry(doc):
 lo=[float('inf')]*3;hi=[-float('inf')]*3;surfaces=[]
 assert len(doc['meshes'])==1 and not doc.get('skins') and not doc.get('animations')
 for mesh in doc['meshes']:
  for p in mesh['primitives']:
   a=doc['accessors'][p['attributes']['POSITION']];lo=[min(x,y) for x,y in zip(lo,a['min'])];hi=[max(x,y) for x,y in zip(hi,a['max'])];surfaces.append({'material':doc['materials'][p['material']]['name'],'triangles':doc['accessors'][p['indices']]['count']//3})
 return {'min':lo,'max':hi,'triangles':sum(x['triangles'] for x in surfaces),'surfaces':surfaces}
def chunk(kind,data,pad=b'\0'):
 data+=pad*((-len(data))%4);return struct.pack('<I4s',len(data),kind)+data

def embed(raw):
 from PIL import Image
 doc,body=gltf(raw);data=bytearray(body);images=[]
 for img in doc['images']:
  name=pathlib.Path(img['uri']).name;assert img['uri']=='../cast/textures/'+name
  src=ROOT/'assets/cast/textures'/name; original=src.read_bytes();im=Image.open(io.BytesIO(original));orig_dim=im.size
  binary=original;mime='image/png';mode='lossless original PNG';dim=im.size
  # Preserve original face resolution, alpha hair/eye/brow. Opaque maps use
  # deterministic JPEG Q92; distant shoes are capped at 512px.
  if im.mode=='RGBA' and im.getchannel('A').getextrema()==(255,255):
   im=im.convert('RGB')
   if name=='clothes-shoes01.png':im.thumbnail((512,512),Image.Resampling.LANCZOS)
   stream=io.BytesIO();im.save(stream,format='JPEG',quality=92,subsampling=0,optimize=True);binary=stream.getvalue();mime='image/jpeg';mode='opaque JPEG Q92';dim=im.size
  data+=b'\0'*(-len(data)%4);start=len(data);data+=binary;idx=len(doc['bufferViews']);doc['bufferViews'].append({'buffer':0,'byteOffset':start,'byteLength':len(binary)})
  img.pop('uri');img.update(bufferView=idx,mimeType=mime,name=name)
  images.append({'name':name,'source_path':str(src.relative_to(ROOT).as_posix()),'license':'CC0-1.0','source_sha256':sha(original),'source_bytes':len(original),'source_dimensions':list(orig_dim),'embedded_sha256':sha(binary),'embedded_bytes':len(binary),'embedded_dimensions':list(dim),'encoding':mode})
 doc['buffers'][0]['byteLength']=len(data);j=chunk(b'JSON',json.dumps(doc,separators=(',',':')).encode(),b' ');bin=chunk(b'BIN\0',bytes(data));result=struct.pack('<4sII',b'glTF',2,12+len(j)+len(bin))+j+bin
 return result,images

def verify_asset(id,b,base,images):
 role,cap,surface_cap,num_textures=SPECS[id];doc,data=gltf(b);assert not any('uri' in v for v in doc['images']+doc['buffers']);assert len(doc['images'])==num_textures
 g=geometry(doc);low=geometry(gltf(base)[0]);assert low['triangles']<g['triangles']<=cap and len(g['surfaces'])==len(low['surfaces'])<=surface_cap
 assert [x['material'] for x in g['surfaces']]==[x['material'] for x in low['surfaces']]
 delta=max(abs(x-y) for k in ['min','max'] for x,y in zip(low[k],g[k]));assert delta<=.02
 assert len(b)<=2_500_000
 for img,record in zip(doc['images'],images):
  assert img['name']==record['name']; v=doc['bufferViews'][img['bufferView']];blob=data[v['byteOffset']:v['byteOffset']+v['byteLength']];assert len(blob)==record['embedded_bytes'] and sha(blob)==record['embedded_sha256'];assert sha((ROOT/record['source_path']).read_bytes())==record['source_sha256'];assert record['license']=='CC0-1.0'
 assert sha(b)==V11_SHA[id], 'V11 exact posed optional asset changed'
 return {'file':id+'.glb','original_role':role,'license':'CC0-1.0','sha256':sha(b),'bytes':len(b),'baseline_sha256':sha(base),'baseline_bytes':len(base),'low_geometry':low,'geometry':g,'max_extent_delta_mm':delta*1000,'embedded_images':images,'static_mesh':True,'external_uris':False}
def main():
 p=argparse.ArgumentParser();m=p.add_mutually_exclusive_group(required=True);m.add_argument('--write',action='store_true');m.add_argument('--verify',action='store_true');a=p.parse_args();out={};total=0
 existing=json.loads(PROVENANCE.read_text('utf8')) if a.verify else None
 for id,(role,*_) in SPECS.items():
  base=(ROOT/'assets/court-extras'/(role+'.glb')).read_bytes()
  if a.write:
   raw=(RAW/(role+'.glb')).read_bytes();b,images=embed(raw);record=verify_asset(id,b,base,images);record['raw_authoring_sha256']=sha(raw);record['raw_authoring_bytes']=len(raw);OUT.mkdir(parents=True,exist_ok=True);(OUT/(id+'.glb')).write_bytes(b)
  else:
   old=existing['assets'][id];b=(OUT/(id+'.glb')).read_bytes();record=verify_asset(id,b,base,old['embedded_images']);record['raw_authoring_sha256']=old['raw_authoring_sha256'];record['raw_authoring_bytes']=old['raw_authoring_bytes'];assert record==old,id
  out[id]=record;total+=len(b);print(id,record['bytes'],'bytes',record['geometry']['triangles'],'tris',len(record['geometry']['surfaces']),'surfaces, grounded extent delta',round(record['max_extent_delta_mm'],3),'mm',record['sha256'])
 assert total<=5_000_000
 index={'schema':1,'license':'CC0-1.0','base_source':'bfa32cddb58896380ef983eaf5601fbc64f57482','upstream_license':'https://static.makehumancommunity.org/about/license.html','original_source_record':'art-source/cast/selected-inputs.json','original_source_sha256':sha((ROOT/'art-source/cast/selected-inputs.json').read_bytes()),'court_profiles_sha256':sha((ROOT/'art-source/cast/court-extras.json').read_bytes()),'original_profile_license':'art-source/cast/LICENSE.ASSETS.md','scope':'courtroom','visual_quality_status':'V11 reposed matched Low/High; review actual camera separately, no independent hardware performance claim.','asset_total_bytes':total,'assets':out}
 if a.write:PROVENANCE.write_text(json.dumps(index,indent=2)+'\n','utf8')
 else:assert existing==index
 print('OPTIONAL HIGH COURT SOURCE PASS',total,'bytes, 2 exact original profiles, no external URI')
if __name__=='__main__':main()
