"""Bounded V14 geometry-only counsel source; all existing textures are reused from Low."""
import argparse, hashlib, json, pathlib, struct
ROOT=pathlib.Path(__file__).resolve().parents[2]
RAW=ROOT/'.playtest/high-court-counsel/raw/CounselAttorney.glb'
LOW=ROOT/'assets/court-extras/CounselAttorney.glb'
OUT=ROOT/'art-source/high_detail/courtroom/counsel_attorney_high.glb'
PROOF=OUT.with_name('provenance-v14-counsel.json')
EXPECTED='300dc49a277491dc5c93c81ac12c6712fce6534c2a5040eae248af2cb614f434'
def sha(b): return hashlib.sha256(b).hexdigest()
def glb(b):
    magic,ver,size,n,kind=struct.unpack_from('<4sIII4s',b)
    assert (magic,ver,size,kind)==(b'glTF',2,len(b),b'JSON')
    return json.loads(b[20:20+n])
def geometry(doc):
    assert len(doc['nodes'])==len(doc['meshes'])==1 and doc['nodes'][0]['mesh']==0
    assert not doc.get('animations') and not doc.get('skins') and not doc.get('cameras')
    primitives=doc['meshes'][0]['primitives'];out=[]
    for p in primitives:
        a=doc['accessors'];v=a[p['attributes']['POSITION']]
        assert list(p['attributes'])==['POSITION','NORMAL','TEXCOORD_0']
        out.append({'material':doc['materials'][p['material']]['name'],'triangles':a[p['indices']]['count']//3,'min':v['min'],'max':v['max']})
    return out
def info(raw,low):
    h,l=glb(raw),glb(low)
    assert not h['images'] and not h['textures'] and all('uri' not in x for x in h['buffers'])
    assert all('baseColorTexture' not in m['pbrMetallicRoughness'] for m in h['materials'])
    for i,m in enumerate(h['materials']):
        original=json.loads(json.dumps(l['materials'][i]));original['pbrMetallicRoughness'].pop('baseColorTexture')
        assert m==original, m['name']
    hg,lg=geometry(h),geometry(l)
    assert len(hg)==len(lg)==6
    assert all((x['material'],x['min'],x['max'])==(y['material'],y['min'],y['max']) for x,y in zip(hg,lg))
    assert sum(x['triangles'] for x in lg)==7427
    assert sum(x['triangles'] for x in hg)==20026 and len(raw)<=550000 and sha(raw)==EXPECTED
    return {'schema':1,'license':'CC0-1.0','reference':'art-source/cast/selected-inputs.json','license_record':'art-source/cast/LICENSE.ASSETS.md','base_revision':'0e196ff592e26087a2f6efecaaf1c1a3c83687a9','role':'CounselAttorney','asset':OUT.name,'sha256':sha(raw),'bytes':len(raw),'base_sha256':sha(low),'base_bytes':len(low),'base_geometry':lg,'high_geometry':hg,'static_mesh':True,'embedded_images':0,'external_uris':False,'material_contract':'Exact existing textured Low material, by ordered name after verifying original posed bounds and no downloaded material texture; no extra image allocation.','source_catalog_sha256':sha((ROOT/'art-source/cast/selected-inputs.json').read_bytes()),'profiles_sha256':sha((ROOT/'art-source/cast/court-extras.json').read_bytes())}
def main():
    parser=argparse.ArgumentParser();mode=parser.add_mutually_exclusive_group(required=True);mode.add_argument('--write',action='store_true');mode.add_argument('--verify',action='store_true');args=parser.parse_args()
    raw=(RAW if args.write else OUT).read_bytes();record=info(raw,LOW.read_bytes())
    if args.write:OUT.write_bytes(raw);PROOF.write_text(json.dumps(record,indent=2)+'\n',encoding='utf8')
    else:assert json.loads(PROOF.read_text('utf8'))==record
    print('V14 counsel geometry-only source PASS',record['bytes'],'bytes',record['sha256'],'; Low 7427 -> High 20026 triangles, 6 exact posed materials, 0 new images')
if __name__=='__main__':main()
