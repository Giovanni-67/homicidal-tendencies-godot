"""Original static waterfront architectural miniature.

Coordinates are Y-up in meters, matching the existing fixed harbor stage.
No third-party meshes, textures, links, animation, scripts, or equipment.
Generate a single self-contained GLB with material-batched indexed meshes.
"""
import json
import math
from pathlib import Path
import struct
import sys


OUT = Path(__file__).resolve().parents[1] / "art-source/high_detail/harbor/harbor_waterfront_facades.glb"


def rgb(hex_color):
    def linear(v):
        v /= 255
        return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4
    return [linear(int(hex_color[i:i+2], 16)) for i in (0, 2, 4)]


PALETTE = [
    ("Distant blue haze", "566978", None),
    ("Weathered slate", "3e5059", None),
    ("Blue concrete", "465863", None),
    ("Muted coastal stone", "555e5c", None),
    ("Shadowed glass", "1c2d38", None),
    ("Parapet and bands", "65747a", None),
    ("Warm occupied windows", "d0bb92", "a69674"),
    ("Dim cool glass", "82979d", None),
]


def sub(a, b):
    return tuple(x-y for x, y in zip(a,b))


def dot(a, b):
    return sum(x*y for x, y in zip(a,b))


def cross(a,b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def mean(seq):
    return tuple(sum(v[i] for v in seq)/len(seq) for i in range(3))


class Batch:
    def __init__(self):
        self.positions = []
        self.normals = []
        self.indices = []
        self.index = {}

    def polygon(self, vertices, outward):
        vertices = list(vertices)
        n = cross(sub(vertices[1],vertices[0]), sub(vertices[2],vertices[0]))
        l = math.sqrt(dot(n,n))
        if l < 1e-9:
            return
        n = tuple(v/l for v in n)
        if dot(n,outward)<0:
            vertices.reverse()
            n = tuple(-v for v in n)
        ids = []
        for p in vertices:
            key = tuple(round(x,6) for x in p+n)
            if key not in self.index:
                self.index[key] = len(self.positions)
                self.positions.append(p)
                self.normals.append(n)
            ids.append(self.index[key])
        for i in range(1,len(ids)-1):
            self.indices.extend((ids[0],ids[i],ids[i+1]))


B = [Batch() for _ in PALETTE]


def box(mat, x, y, z, w, h, d, bevel=0):
    """Convex beveled plan, genuine planar sides and roof; no duplicate faces."""
    if min(w,h,d)<=0:
        raise ValueError("Non-positive box")
    l,r=x-w/2,x+w/2
    a,c=z-d/2,z+d/2
    b=min(bevel,w*.2,d*.2)
    if b>0:
        plan=[(l+b,a),(r-b,a),(r,a+b),(r,c-b),(r-b,c),(l+b,c),(l,c-b),(l,a+b)]
    else:
        plan=[(l,a),(r,a),(r,c),(l,c)]
    bot=[(px,y, pz) for px,pz in plan]
    top=[(px,y+h,pz) for px,pz in plan]
    mid=(x,y+h/2,z)
    B[mat].polygon(bot,(0,-1,0))
    B[mat].polygon(top,(0,1,0))
    for i in range(len(plan)):
        j=(i+1)%len(plan)
        v=[bot[i],bot[j],top[j],top[i]]
        B[mat].polygon(v,sub(mean(v),mid))


def panel(mat,x,y,z,w,h):
    B[mat].polygon([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),
                    (x+w/2,y+h/2,z),(x-w/2,y+h/2,z)], (0,0,1))


# Layered distant skyline: restrained broad silhouettes and roof setbacks.
for i in range(10):
    x=-24+i*5.3
    h=3.2+(i*7%8)*.72
    w=3.65+.32*(i%3)
    box(0,x,0,-29,w,h,1.10,.10)
    if i%3!=2:
        box(0,x+(.35 if i%2 else -.32),h,-29,w*.57,.28+.13*(i%3),.77,.05)
    for row in range(1,int(h/.85)):
        # Faint window rows on the far layer, no competing bright emissions.
        for col in range(3):
            panel(4,x+(col-1)*.70,row*.82,-28.444,.34,.26)

# Near waterfront. Retain the authored building locations, occupied window
# positions and skyline light rhythm from the Low tableau.
for i in range(12):
    h=1.6+(i*17%7)*.62
    x=-20+i*3.6
    front=-19.90
    base_mat=1+i%3
    box(base_mat,x,0,-21,3.10,h,2.20,.075)
    # Ground floor recess with vertical structural bays.
    panel(4,x,.24,front+.002,2.70,.30)
    for col in range(4):
        panel(5,x-1.02+col*.68,.24,front+.004,.045,.30)
    if i%3==0:
        panel(7,x+.34,.24,front+.006,.23,.18)
    # Physical cornice, subtle corner structure, and staggered rooftops.
    box(5,x,h-.035,-21,3.17,.095,2.25,.032)
    box(base_mat,x,h+.06,-21,2.88,.15,2.00,.05)
    if i%3!=1:
        box(base_mat,x-.32,h+.21,-21,1.35,.31+.15*(i%3),1.12,.04)
        box(5,x-.32,h+.52+.15*(i%3),-21,1.42,.045,1.18,.02)
    if i%4==2:
        box(5,x+.84,h+.21,-21,.42,.35,.62,.025)
    # Broad pilasters and floor bands create real architectural depth without
    # a separate object/draw for every window.
    for side in (-1,1):
        box(5,x+side*1.43,.47,front-.012,.075,max(.3,h-.60),.08,.015)
    for row in range(1,math.ceil(h/.62)):
        y=row*.59
        if y+.16>=h-.05:
            continue
        for col in range(5):
            wx=x-1.06+col*.54
            panel(4,wx,y,front+.002,.335,.265)
            if (col*17+row*31+i*7+col*row)%11<4:
                panel(6,wx,y,front+.006,.18+.06*(col%2),.17)
            elif (i+col+row)%5==0:
                panel(7,wx,y,front+.005,.22,.15)
            # Some windows have a vertical mullion, not a generic luminous dot.
            if (i+row)%3==0:
                panel(5,wx,y,front+.009,.021,.265)
        by=y+.26
        if by<h-.10:
            box(5,x,by-.016,front-.008,2.88,.032,.07,.008)


parts=[]
buffer=bytearray()
views=[]
accessors=[]


def append_view(data, target):
    while len(buffer)%4:
        buffer.append(0)
    offset=len(buffer)
    buffer.extend(data)
    views.append({"buffer":0,"byteOffset":offset,"byteLength":len(data),"target":target})
    return len(views)-1


def vector_accessor(values, position=False):
    data=b"".join(struct.pack("<3f",*v) for v in values)
    a={"bufferView":append_view(data,34962),"componentType":5126,"count":len(values),"type":"VEC3"}
    if position:
        a["min"]=[min(v[i] for v in values) for i in range(3)]
        a["max"]=[max(v[i] for v in values) for i in range(3)]
    accessors.append(a)
    return len(accessors)-1


for mat,batch in enumerate(B):
    if not batch.indices:
        continue
    assert len(batch.positions)<65535
    pos=vector_accessor(batch.positions,True)
    normals=vector_accessor(batch.normals)
    idx_data=struct.pack("<"+"H"*len(batch.indices),*batch.indices)
    accessors.append({"bufferView":append_view(idx_data,34963),
        "componentType":5123,"count":len(batch.indices),"type":"SCALAR"})
    parts.append({"attributes":{"POSITION":pos,"NORMAL":normals},
                  "indices":len(accessors)-1,"material":mat,"mode":4})

materials=[]
for name,color,emission in PALETTE:
    m={"name":name,"pbrMetallicRoughness":{"baseColorFactor":rgb(color)+[1],
         "metallicFactor":0,"roughnessFactor":.8}}
    if emission:
        m["emissiveFactor"]=rgb(emission)
    materials.append(m)

payload={"asset":{"version":"2.0","generator":"Original harbor waterfront miniature"},
         "scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"name":"WaterfrontFacadeMesh","mesh":0}],
         "meshes":[{"name":"WaterfrontFacades","primitives":parts}],"materials":materials,
         "buffers":[{"byteLength":len(buffer)}],"bufferViews":views,"accessors":accessors}
j=json.dumps(payload,separators=(",",":"),ensure_ascii=True).encode()
j+=b" "*((-len(j))%4)
buffer.extend(b"\x00"*((-len(buffer))%4))
glb=struct.pack("<4sII",b"glTF",2,12+8+len(j)+8+len(buffer))
glb+=struct.pack("<I4s",len(j),b"JSON")+j+struct.pack("<I4s",len(buffer),b"BIN\x00")+buffer
if sys.argv[1:] == ["--verify"]:
    assert OUT.read_bytes() == glb, "Reviewed harbor model differs from deterministic source"
elif not sys.argv[1:]:
    OUT.write_bytes(glb)
else:
    raise SystemExit("Usage: build_harbor_waterfront.py [--verify]")
triangles=sum(len(b.indices)//3 for b in B)
assert triangles<=14000 and len(glb)<600000,(triangles,len(glb))
print(f"Original static waterfront: {triangles} triangles, {len(parts)} material surfaces, {len(glb)} bytes")
