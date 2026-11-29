"""Author a rounded derivative of the already-reviewed CC0 oak; no external code."""
import hashlib,json,math,struct
from pathlib import Path
folder=Path(__file__).resolve().parents[1]/'assets/wetland'
source=folder/'tree_oak_dark.glb';b=source.read_bytes();source_hash=hashlib.sha256(b).hexdigest();n=struct.unpack_from('<I',b,12)[0];g=json.loads(b[20:20+n]);binary=b[28+n:]
def read(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];c={'VEC3':3,'SCALAR':1}[a['type']];fmt={5126:'f',5123:'H',5125:'I'}[a['componentType']]
 assert not v.get('byteStride')
 return list(struct.unpack_from('<'+str(a['count']*c)+fmt,binary,v.get('byteOffset',0)+a.get('byteOffset',0)))
def subdivide(p,faces):
 neighbors=[set() for _ in p];edges={}
 for a,b,c in faces:
  for x,y,z in [(a,b,c),(b,c,a),(c,a,b)]:
   neighbors[x].add(y);neighbors[y].add(x);edges.setdefault(tuple(sorted((x,y))),[]).append(z)
 result=[]
 for i,v in enumerate(p):
  ring=neighbors[i]
  if not ring:result.append(v[:]);continue
  beta=3/16 if len(ring)==3 else 3/(8*len(ring))
  result.append([(1-len(ring)*beta)*v[k]+beta*sum(p[j][k] for j in ring) for k in range(3)])
 ids={}
 for (x,y),opposite in edges.items():
  ids[x,y]=len(result)
  result.append([.375*(p[x][k]+p[y][k])+.125*(p[opposite[0]][k]+p[opposite[1]][k]) if len(opposite)==2 else .5*(p[x][k]+p[y][k]) for k in range(3)])
 out=[]
 for a,b,c in faces:
  ab=ids[tuple(sorted((a,b)))];bc=ids[tuple(sorted((b,c)))];ca=ids[tuple(sorted((c,a)))]
  out.extend([(a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)])
 return result,out
chunks=[];views=[];accessors=[];primitives=[]
def put(data,fmt,kind,width):
 while sum(map(len,chunks))%4:chunks.append(b'\0')
 offset=sum(map(len,chunks));raw=struct.pack('<'+str(len(data))+fmt,*data);chunks.append(raw)
 views.append(dict(buffer=0,byteOffset=offset,byteLength=len(raw)))
 a=dict(bufferView=len(views)-1,componentType=5126 if fmt=='f' else 5125,count=len(data)//width,type=kind)
 if kind=='VEC3':a.update(min=[min(data[k::3]) for k in range(3)],max=[max(data[k::3]) for k in range(3)])
 accessors.append(a);return len(accessors)-1
for primitive in g['meshes'][0]['primitives']:
 flat=read(primitive['attributes']['POSITION']);ix=read(primitive['indices']);normals=read(primitive['attributes']['NORMAL'])
 if g['materials'][primitive['material']]['name'].startswith('leaf'):
  unique={};points=[];mapping=[]
  for i in range(0,len(flat),3):
   v=flat[i:i+3];key=tuple(round(x,6) for x in v)
   if key not in unique:unique[key]=len(points);points.append(v)
   mapping.append(unique[key])
  faces=[tuple(mapping[x] for x in ix[i:i+3]) for i in range(0,len(ix),3)]
  faces=[f for f in faces if len(set(f))==3]
  for _ in range(2):points,faces=subdivide(points,faces)
  normals=[[0.,0.,0.] for _ in points]
  for a,b,c in faces:
   u=[points[b][k]-points[a][k] for k in range(3)];v=[points[c][k]-points[a][k] for k in range(3)]
   normal=[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]]
   for i in (a,b,c):normals[i]=[normals[i][k]+normal[k] for k in range(3)]
  normals=[x/max(1e-9,math.sqrt(sum(y*y for y in v))) for v in normals for x in v]
  flat=[x for v in points for x in v];ix=[x for f in faces for x in f]
 primitives.append(dict(attributes=dict(POSITION=put(flat,'f','VEC3',3),NORMAL=put(normals,'f','VEC3',3)),indices=put(ix,'I','SCALAR',1),material=primitive['material']))
data=b''.join(chunks);data+=b'\0'*((-len(data))%4)
doc=dict(asset=dict(version='2.0',copyright='Kenney CC0; authored Loop-subdivision leaf derivative',generator='tools/soften_foliage.py'),scene=0,scenes=[dict(nodes=[0])],nodes=g['nodes'],meshes=[dict(primitives=primitives)],materials=g['materials'],bufferViews=views,accessors=accessors,buffers=[dict(byteLength=len(data))])
raw=json.dumps(doc,separators=(',',':')).encode();raw+=b' '*((-len(raw))%4)
result=struct.pack('<III',0x46546c67,2,28+len(raw)+len(data))+struct.pack('<II',len(raw),0x4e4f534a)+raw+struct.pack('<II',len(data),0x004e4942)+data
(folder/'tree_oak_soft.glb').write_bytes(result)
records=json.loads((folder/'manifest.json').read_text());records=[r for r in records if r['file']!='tree_oak_soft.glb']
records.append(dict(file='tree_oak_soft.glb',bytes=len(result),sha256=hashlib.sha256(result).hexdigest(),creator='Kenney; authored leaf subdivision',license='CC0-1.0',source='https://kenney.nl/assets/nature-kit',derivedFrom='tree_oak_dark.glb',sourceSha256=source_hash,generator='tools/soften_foliage.py'))
(folder/'manifest.json').write_text(json.dumps(records,indent=2)+'\n');print('ROUNDED LEAF DERIVATIVE:',len(result),'bytes')
