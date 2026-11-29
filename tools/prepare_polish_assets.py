"""Extract only reviewed data assets; author small seamless surface textures offline."""
import hashlib,json,math,random,struct,zlib,zipfile
from pathlib import Path,PurePosixPath
ROOT=Path(__file__).resolve().parents[1]
archive=ROOT/'../../work/m6-kenney-furniture.zip'
target=ROOT/'assets/props/furniture'
target.mkdir(parents=True,exist_ok=True)
selected=['loungeChair','tableCoffee','lampRoundFloor','lampRoundTable','bookcaseOpen','books','kitchenSink','kitchenStove','kitchenCoffeeMachine']
selected+=['loungeSofaLong','cabinetTelevisionDoors','televisionModern','tableRound','chairModernCushion','kitchenCabinetDrawer','kitchenFridge','kitchenCabinetUpper']
records=[]
with zipfile.ZipFile(archive) as z:
 for member in z.infolist():
  p=PurePosixPath(member.filename)
  assert not p.is_absolute() and '..' not in p.parts and member.file_size<5_000_000
 license=z.read('License.txt')
 assert b'Creative Commons Zero' in license and b'Kenney' in license
 (target/'LICENSE.txt').write_bytes(license)
 for name in selected:
  member='Models/GLTF format/'+name+'.glb';data=z.read(member)
  assert data[:4]==b'glTF' and struct.unpack_from('<II',data,4)==(2,len(data)) and len(data)<200_000
  size=struct.unpack_from('<I',data,12)[0];g=json.loads(data[20:20+size])
  assert not g.get('extensionsRequired')
  assert all('uri' not in x for k in ['buffers','images'] for x in g.get(k,[]))
  assert all(v.get('byteOffset',0)+v['byteLength']<=len(data)-28-size for v in g['bufferViews'])
  (target/(name+'.glb')).write_bytes(data)
  records.append(dict(file=name+'.glb',bytes=len(data),sha256=hashlib.sha256(data).hexdigest(),creator='Kenney',license='CC0-1.0',source='https://kenney.nl/assets/furniture-kit',archiveMember=member))
(target/'manifest.json').write_text(json.dumps(records,indent=2)+'\n')
textures=ROOT/'assets/materials/polish';textures.mkdir(exist_ok=True)
def png(name,fn):
 n=256;r=random.Random(6001);raw=bytearray()
 for y in range(n):
  raw.append(0)
  for x in range(n):
   raw.extend(max(0,min(255,int(c))) for c in fn(x,y,r))
 def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data))
 data=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',n,n,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b'')
 (textures/(name+'.png')).write_bytes(data)
def oak(x,y,r):
 grain=math.sin(x*.12+math.sin(y*math.tau/256)*2)*6+math.sin(x*.7+math.sin(y*math.tau/256)*3)*2
 tone=(y//64)*2+r.uniform(-2,2)+grain
 seam= -24 if y%64<1 else 0
 return [153+tone+seam,119+tone+seam,78+tone+seam]
png('oak',oak)
png('linen',lambda x,y,r:[190+((x%3)+(y%3)-2)*3+r.uniform(-3,3)]*3)
png('ceiling',lambda x,y,r:[218-(14 if r.random()<.035 else 0)+r.uniform(-2,2)]*3)
png('enamel',lambda x,y,r:[210+r.uniform(-2,2)]*3)
print('VETTED FURNITURE AND AUTHORED SURFACES:',sum(x['bytes'] for x in records),'model bytes')
