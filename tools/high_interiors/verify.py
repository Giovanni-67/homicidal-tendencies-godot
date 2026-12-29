#!/usr/bin/env python3
"""Offline exact-byte and self-contained visual-asset provenance check."""
import argparse,hashlib,json,struct
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]
ASSETS=ROOT/'art-source/high_detail/apartment'
METRO=ROOT/'art-source/high_detail/metro'
BUDGETS={'bookcaseOpen':(2600,1),'books':(1450,1),'lampRoundTable':(1000,3),'lampRoundFloor':(1000,3)}

def digest(data):return hashlib.sha256(data).hexdigest()

def verify(p,expected,count):
    actual=p.read_bytes()
    assert len(actual)==count and digest(actual)==expected,(p,'hash/size changed')
    return actual

def inspect(data,spec):
    assert struct.unpack_from('<4sII',data)==(b'glTF',2,len(data))
    length,kind=struct.unpack_from('<II',data,12);assert kind==0x4e4f534a
    m=json.loads(data[20:20+length])
    bin_length,bin_kind=struct.unpack_from('<II',data,20+length)
    assert bin_kind==0x004e4942 and 28+length+bin_length==len(data)
    assert len(m['buffers'])==1 and 'uri' not in m['buffers'][0]
    assert all('bufferView' in i and 'uri' not in i for i in m.get('images',[]))
    assert not m.get('extensionsRequired') and not any(m.get(k) for k in ('animations','skins','cameras'))
    assert 'KHR_lights_punctual' not in m.get('extensionsUsed',[])
    assert len(m['meshes'])==len(m['nodes'])==1
    ps=m['meshes'][0]['primitives']
    triangles=sum(m['accessors'][p['indices']]['count']//3 for p in ps)
    assert all(p.get('mode',4)==4 for p in ps)
    tri_budget,mat_budget=BUDGETS[spec['runtime_id']]
    assert triangles==spec['triangles']<=tri_budget
    assert len(ps)==len(m['materials'])==spec['material_surfaces']<=mat_budget
    assert all(v.get('alphaMode','OPAQUE')=='OPAQUE' for v in m['materials'])
    return triangles,len(ps)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory',type=Path,default=ASSETS)
    parser.add_argument('--source',type=Path,help='Optional locally retained original inputs')
    a=parser.parse_args()
    prov=json.loads((ASSETS/'provenance.json').read_text(encoding='utf-8'))
    assert set(BUDGETS)=={s['runtime_id'] for s in prov['assets']}
    found={p.name for p in a.directory.glob('*.glb')}
    originals={s['file'] for s in prov['assets']}
    # Legacy upstream rebuild only regenerates the prior four. The new
    # apartment-only authored atlas has its own independent source manifest
    # and canonical verify_polish_assets.py checks, without altering Metro.
    new_file='apartment_lounge_dressing.glb'
    assert found-{new_file}==originals
    if a.directory.resolve()==ASSETS.resolve():assert new_file in found
    if new_file in found:
        v14=json.loads((ASSETS/'v14-dressing.json').read_text(encoding='utf-8'))
        assert v14['file']==new_file and v14['scopes']==['apartment'] and v14['bytes']<1_000_000
        verify(a.directory/new_file,v14['sha256'],v14['bytes'])
    total=metro_total=0
    seen={}
    for s in prov['assets']:
        assert s['source_license']=='CC0-1.0' and s['source_credit'] and s['source_files']
        assert s['source_url'].startswith('https://') and s['source_license_url'].startswith('https://')
        ref=s['low_reference'];assert ref['license']=='CC0-1.0'
        assert digest((ROOT/ref['file']).read_bytes())==ref['sha256']
        b=verify(a.directory/s['file'],s['sha256'],s['bytes'])
        tr,ma=inspect(b,s);total+=len(b)
        if 'metro' in s['scopes']:
            assert verify(METRO/s['file'],s['sha256'],s['bytes'])==b
            metro_total+=len(b)
        for f in s['source_files']:
            assert f['url'].startswith('https://') and len(f['sha256'])==64
            if f['file'] in seen:assert seen[f['file']]==f
            else:seen[f['file']]=f
            if a.source:
                p=(a.source/f['file']).resolve();assert p.is_relative_to(a.source.resolve())
                verify(p,f['sha256'],f['bytes'])
        print(f"{s['runtime_id']}: {len(b):,} bytes; {tr} triangles; {ma} surfaces; scopes {', '.join(s['scopes'])}")
    assert total==prov['asset_total_bytes']<2_000_000
    assert metro_total==prov['metro_shared_total_bytes']<2_000_000
    assert sum(f['bytes'] for f in seen.values())==prov['selected_upstream_total_bytes']<3_000_000
    print(f"Optional interior authored assets PASS: Apartment {total:,} bytes; shared Metro {metro_total:,} bytes; Low unchanged")

if __name__=='__main__':main()
