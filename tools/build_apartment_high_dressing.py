#!/usr/bin/env python3
"""Author a bounded, visual-only apartment lounge atlas/mesh, no engine needed."""
from pathlib import Path
import hashlib, io, json, math, struct, argparse
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps
ROOT=Path(__file__).resolve().parents[1]
DEST=ROOT/'art-source/high_detail/apartment'
REF=DEST/'v14-reference'
D=2048
rng=np.random.default_rng(140127)
SOURCES={
'palm':('homer-palm-tree-nassau.jpg','79c3135a884e956b9a3aed735ab3eedaa352d4ee53a2fef90c3e3b469b6a7296','https://www.metmuseum.org/art/collection/search/11131','https://collectionapi.metmuseum.org/api/collection/v1/iiif/11131/2030418/main-image','Palm Tree, Nassau (1898; 10.228.6)'),
'boats':('homer-fishing-boats-key-west.jpg','a7f1cab96d79aa5fb8cebe24e1695e7410ab8ffa23e32e72ab37bc50f93b1360','https://www.metmuseum.org/art/collection/search/11120','https://collectionapi.metmuseum.org/api/collection/v1/iiif/11120/29605/main-image','Fishing Boats, Key West (1903; 10.228.1)'),
'wallart':('homer-a-wall-nassau.jpg','c9750228db3b8f7bf1c5c13faeBA12e6cc59d46a864ec3623a43615b744a0a20'.lower(),'https://www.metmuseum.org/art/collection/search/11147','https://collectionapi.metmuseum.org/api/collection/v1/iiif/11147/29608/main-image','A Wall, Nassau (1898; 10.228.9)')}
PLASTER=ROOT/'assets/materials/PaintedPlaster017_1K-JPG_Color.jpg'
PLASTER_SHA='ed8a69a6437de9d41d2cf380f7e6a216232fc4754f256c3405985c857547ffef'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
atlas=Image.new('RGB',(D,D),(120,118,103))
tiles={}
source_records=[]

def place(name,im,xy):
    x,y=xy
    im=im.convert('RGB')
    w,h=im.size
    assert x>=8 and y>=8 and x+w<=D-8 and y+h<=D-8
    for a,b,c,d in tiles.values():
        assert x+w+8<a-8 or x-8>c+8 or y+h+8<b-8 or y-8>d+8, (name,xy,(a,b,c,d))
    # Edge bleed keeps artwork and swatches clean under filtered mipmaps.
    atlas.paste(im,(x,y))
    atlas.paste(im.crop((0,0,w,1)).resize((w,8)),(x,y-8))
    atlas.paste(im.crop((0,h-1,w,h)).resize((w,8)),(x,y+h))
    atlas.paste(im.crop((0,0,1,h)).resize((8,h)),(x-8,y))
    atlas.paste(im.crop((w-1,0,w,h)).resize((8,h)),(x+w,y))
    for dx,dy,sx,sy in [(-8,-8,0,0),(w,-8,w-1,0),(-8,h,0,h-1),(w,h,w-1,h-1)]:
        atlas.paste(Image.new('RGB',(8,8),im.getpixel((sx,sy))),(x+dx,y+dy))
    tiles[name]=(x,y,x+w,y+h)

def texture(w,h,base,texture=2.0,kind='plain'):
    yy,xx=np.mgrid[0:h,0:w]
    xx=xx/w; yy=yy/h
    noise=rng.normal(0,texture,(h,w))
    if kind=='wood':
        noise+=5*np.sin(2*np.pi*(14*yy+0.27*np.sin(xx*8)+0.12*np.sin(xx*34+yy*15)))
        noise+=2.5*np.sin(2*np.pi*(47*yy+0.3*np.sin(xx*10+yy*4)))
    elif kind=='brushed': noise+=1.5*np.sin(yy*120)
    elif kind=='plaster': noise+=1.3*np.sin(xx*13+yy*4)+1.7*np.cos(yy*12-xx*6)
    rgb=np.clip(np.array(base,dtype=float)[None,None,:]+noise[:,:,None],0,255).astype('uint8')
    return Image.fromarray(rgb,'RGB')

def artwork(which,maxsize,xy):
    file,digest,page,url,title=SOURCES[which]
    p=REF/file
    assert sha(p)==digest,(p,'source hash mismatch')
    with Image.open(p) as im:
        im=im.convert('RGB')
        before=im.size
        # The Key West scan has an exterior black scanner rim; trim only 6
        # pixels, preserve the subject, paper and aspect. Other full scans kept.
        if which=='boats':im=im.crop((6,6,im.width-6,im.height-6))
        im.thumbnail(maxsize,Image.Resampling.LANCZOS)
        place(which,im,xy)
        source_records.append({'file':str(p.relative_to(ROOT)).replace('\\','/'),'sha256':digest,'bytes':p.stat().st_size,
          'source_dimensions':before,'atlas_dimensions':im.size,'page':page,'image_url':url,'artist':'Winslow Homer','title':title,
          'credit':'The Metropolitan Museum of Art, Amelia B. Lazarus Fund, 1910','license':'Public Domain / Met Open Access (CC0)',
          'license_url':'https://www.metmuseum.org/policies/frequently-asked-questions-image-and-data-resources'})
def build_atlas():
    artwork('palm',(540,785),(16,16))
    artwork('boats',(850,545),(580,16))
    artwork('wallart',(850,600),(580,585))
    # Anti-glare display: off, no trademark or broadcast content, subtle
    # reflected daylight in the glass, not a bright opaque gray rectangle.
    w,h=540,320; yy,xx=np.mgrid[0:h,0:w];x=xx/w;y=yy/h
    refl=np.exp(-((x-.20)/.23)**2-((y-.29)/.37)**2)
    stripes=(.5+.5*np.sin((y+.17*x)*70))*refl
    light=9*refl+1.7*stripes+2.3*(1-y)
    arr=np.uint8(np.clip(np.array([13,21,25])[None,None,:]+light[:,:,None]+rng.normal(0,.65,(h,w,1)),0,255))
    place('screen',Image.fromarray(arr,'RGB').filter(ImageFilter.GaussianBlur(.45)),(16,825))
    assert sha(PLASTER)==PLASTER_SHA
    with Image.open(PLASTER) as im:
        gray=np.asarray(ImageOps.fit(im.convert('L'),(1000,600),Image.Resampling.LANCZOS),dtype=float)
    delta=(gray-np.median(gray))*.60
    yy,xx=np.mgrid[0:600,0:1000]
    # Subtle, original tint of the actual CC0 plaster, with a slight warm
    # variation rather than paint stripes or artificial grain.
    RGB=np.array([151,166,154],float)[None,None,:]+delta[:,:,None]+1.2*np.sin(xx[:,:,None]*.014)
    # Baked small contact shadows only for the two walnut frames on this
    # flat feature wall. No added shadow-casting geometry/light pass.
    xm=xx/1000*6.42-3.21;ym=2.925-yy/600*2.78
    for z,fw,fh in [(-4.6,.86,1.02),(-3.2,1.08,.76)]:
        uc=(-3.70-z)+.025;yc=2.10-.028
        dx=np.maximum(np.abs(xm-uc)-fw*.5,0);dy=np.maximum(np.abs(ym-yc)-fh*.5,0)
        shadow=.065*np.exp(-(dx*dx+dy*dy)/(.035*.035))
        RGB*=1-shadow[:,:,None]
    place('wall',Image.fromarray(np.uint8(np.clip(RGB,0,255)),'RGB'),(16,1220))
    place('wood',texture(540,224,(87,62,41),2.8,'wood'),(1460,16))
    place('woodedge',texture(260,128,(126,93,62),1.2,'wood'),(1460,264))
    place('mat',texture(260,128,(232,222,201),1.0),(1744,264))
    place('trim',texture(260,144,(218,211,193),1.5,'plaster'),(1460,414))
    place('trimshade',texture(260,144,(167,158,140),1.2,'plaster'),(1744,414))
    place('metal',texture(260,140,(36,42,43),1.1,'brushed'),(1460,582))
    place('bronze',texture(260,140,(88,72,54),1.2,'brushed'),(1744,582))
    place('black',texture(260,140,(14,18,19),.8),(1460,746))
    place('glass',texture(260,140,(95,122,129),1.2),(1744,746))
    place('stucco',texture(260,140,(196,174,144),1.4,'plaster'),(1460,910))
    place('stucco2',texture(260,140,(165,177,169),1.3,'plaster'),(1744,910))
    place('roof',texture(260,122,(103,110,105),1.4),(1460,1074))
    place('trunk',texture(260,122,(122,110,85),2.0,'wood'),(1744,1074))
    place('palmshade',texture(260,122,(65,97,76),2.5,'wood'),(1040,1220))
    place('palmlight',texture(260,122,(101,131,89),2.0,'wood'),(1324,1220))
    place('skygray',texture(260,122,(147,162,165),1.0),(1608,1220))
    place('ground',texture(260,120,(118,125,105),2.1),(1040,1366))
    place('warmdot',texture(100,80,(143,117,63),.4),(1324,1366))
    source_records.append({'file':str(PLASTER.relative_to(ROOT)).replace('\\','/'),'sha256':PLASTER_SHA,
      'bytes':PLASTER.stat().st_size,'title':'Painted Plaster 017 (existing source; tinted derivative)',
      'page':'https://ambientcg.com/view?id=PaintedPlaster017','license':'CC0-1.0','license_url':'https://docs.ambientcg.com/license/'})

# Geometry in exact apartment world-space metres, authored primitive faces
# with distinct atlas UVs, explicit outward normals, no collision/light.
verts=[]; normals=[]; uv=[]; indices=[]; regions={}
def V(x):return np.asarray(x,dtype=float)
def unit(x):return x/max(np.linalg.norm(x),1e-12)
def quad_points(points,tile,region):
    p=list(map(V,points));normal=unit(np.cross(p[1]-p[0],p[2]-p[0]))
    assert np.linalg.norm(normal)>.99
    a,b,c,d=tiles[tile]; x0=(a+.5)/D; x1=(c-.5)/D; y0=(b+.5)/D; y1=(d-.5)/D
    base=len(verts)
    verts.extend(p);normals.extend([normal]*4);uv.extend([(x0,y0),(x0,y1),(x1,y1),(x1,y0)])
    indices.extend([base,base+1,base+2,base,base+2,base+3])
    regions[region]=regions.get(region,0)+2
def plane(c,u,v,w,h,tile,region):
    c,u,v=V(c),unit(V(u)),unit(V(v))
    quad_points([c-u*w/2+v*h/2,c-u*w/2-v*h/2,c+u*w/2-v*h/2,c+u*w/2+v*h/2],tile,region)
def box(c,u,v,n,w,h,d,tile,region):
    c,u,v,n=V(c),unit(V(u)),unit(V(v)),unit(V(n))
    # Local axes u cross v = n.
    assert np.dot(np.cross(u,v),n)>.99
    plane(c+n*d/2,u,v,w,h,tile,region);plane(c-n*d/2,-u,v,w,h,tile,region)
    plane(c+u*w/2,-n,v,d,h,tile,region);plane(c-u*w/2,n,v,d,h,tile,region)
    plane(c+v*h/2,u,-n,w,d,tile,region);plane(c-v*h/2,u,n,w,d,tile,region)
def worldbox(c,size,tile,region):
    box(c,[1,0,0],[0,1,0],[0,0,1],*size,tile,region)
def orientation(yaw):
    u=V([math.cos(yaw),0,-math.sin(yaw)]);v=V([0,1,0]);return u,v,np.cross(u,v)
def frame(c,w,h,yaw,art,region):
    c=V(c);u,v,n=orientation(yaw)
    back=c-n*.006
    box(back,u,v,n,w,h,.032,'wood',region)
    # Recessed backing mat is an actual surface, with aspect-correct paper.
    openingw=w-.105; openingh=h-.105
    plane(c+n*.017,u,v,openingw,openingh,'mat',region)
    a,b,cc,dd=tiles[art];aspect=(cc-a)/(dd-b)
    availw=openingw-.065;availh=openingh-.065
    pw=min(availw,availh*aspect);ph=pw/aspect
    plane(c+n*.0185,u,v,pw,ph,art,region)
    # Four solid walnut perimeter rails, plus inset narrow highlight.
    for side in [-1,1]:
        box(c+v*side*(h-.040)/2+n*.020,u,v,n,w,.040,.032,'wood',region)
        box(c+u*side*(w-.040)/2+n*.020,u,v,n,.040,h-.080,.032,'wood',region)
        box(c+v*side*(h-.082)/2+n*.031,u,v,n,w-.080,.010,.006,'woodedge',region)
        box(c+u*side*(w-.082)/2+n*.031,u,v,n,.010,h-.090,.006,'woodedge',region)

def make_geometry():
    west=math.pi/2
    u,v,n=orientation(west)
    # Real wall plane is x=-8.925. Inset decorative paint only, clear of baseboard,
    # trim, existing physical wall, TV/frames/cabinet. All noncasting.
    plane((-8.918,1.535,-3.70),u,v,6.42,2.78,'wall','lounge_wall')
    frame((-8.88,2.1,-4.6),.86,1.02,west,'palm','lounge_art')
    frame((-8.88,2.1,-3.2),1.08,.76,west,'boats','lounge_art')
    frame((3.92,1.9,-4.7),1.65,1.2,-west,'boats','reading_art')
    frame((3.92,1.9,-2.4),.95,1.2,-west,'palm','reading_art')
    frame((4.08,1.9,-3.8),1.2,1.35,west,'palm','bedroom_art')
    frame((-8.88,1.83,1.25),1.2,1.4,west,'wallart','entry_art')
    frame((-.6,1.9,6.88),1.5,1.1,math.pi,'boats','entry_art')
    frame((4.6,1.95,6.88),1.0,1.3,math.pi,'wallart','entry_art')
    frame((-4.9,1.7,6.88),.76,.96,math.pi,'palm','entry_art')
    # TV retains actual cabinet contact y=.7 and prior 1.1m width, existing
    # width/depth/height envelope 1.1 x ~.73 x ~.206. Front faces +X.
    center=V([-8.35,1.115,-3.0])
    box(center-n*.012,u,v,n,1.1,.617,.054,'metal','television')
    plane(center+n*.017,u,v,1.065,.600,'screen','television')
    for side in [-1,1]:
        box(center+v*side*.305+n*.023,u,v,n,1.1,.010,.021,'black','television')
        box(center+u*side*.545+n*.023,u,v,n,.010,.601,.021,'black','television')
    # Stable foot supported by measured cabinet top and thick joint to casing.
    box((-8.35,.715,-3),u,v,n,.34,.03,.17,'metal','television')
    box((-8.35,.769,-3),u,v,n,.10,.082,.068,'metal','television')
    box(center+u*.47-v*.299+n*.036,u,v,n,.013,.004,.004,'warmdot','television')
    # Existing real shutter slats still remain and cast the same daylight.
    # Add moulded casing, dark interior frame reveal, bottom sill and latch.
    for x,opening in [(-6.65,4.12),(-2.25,4.32),(2.25,4.32),(6.65,4.12)]:
        for y in [1.012,2.699]:
            worldbox((x,y,-6.838),(opening+.09,.047,.065),'trim','window_trim')
            worldbox((x,y+(.029 if y<2 else -.029),-6.806),(opening+.06,.010,.018),'trimshade','window_trim')
        for s in [-1,1]:
            worldbox((x+s*(opening/2+.007),1.858,-6.835),(.05,1.75,.055),'trim','window_trim')
            worldbox((x+s*(opening/2-.027),1.858,-6.806),(.010,1.70,.014),'trimshade','window_trim')
        worldbox((x,.957,-6.80),(opening+.20,.053,.18),'trim','window_trim')
        for s in [-1,1]:
            worldbox((x+s*.033,1.59,-6.805),(.036,.103,.024),'bronze','window_hardware')
            worldbox((x+s*.033,1.59,-6.781),(.015,.046,.028),'metal','window_hardware')
    # Distant exterior visible only through existing glass/slats. Physical
    # parallax volumes, no building/collider/actor changes, no new lights.
    for k,(x,z,w,h,d) in enumerate([(-17,-21,6,7.1,2.8),(-10,-18.8,5.1,6.2,3.2),(-4.5,-26,6.5,8.7,3.4),(2.5,-20.5,4.9,6.7,2.4),(9,-23,5.6,8.0,3.1),(15.2,-18.8,4.7,5.6,2.7)]):
        y=-3+h/2
        style='stucco' if k%2==0 else 'stucco2'
        worldbox((x,y,z),(w,h,d),style,'exterior_buildings')
        worldbox((x,-3+h+.08,z),(w+.22,.20,d+.17),'roof','exterior_buildings')
        # Recessed facade bays with individual slate-blue glass and concrete
        # frame ledges; readable as architecture behind shutters.
        front=z+d/2+.008
        rows=max(2,int(h/1.55));cols=max(2,int(w/1.13))
        for i in range(rows):
            yy=-2.5+(i+.55)*(h-.65)/rows
            for l in range(cols):
                xx=x-w/2+(l+.5)*w/cols
                plane((xx,yy,front),(1,0,0),(0,1,0),.61,.74,'glass','exterior_windows')
                plane((xx,yy-.405,front+.014),(1,0,0),(0,1,0),.74,.05,'trimshade','exterior_windows')
                plane((xx,yy+.405,front+.011),(1,0,0),(0,1,0),.74,.036,'trim','exterior_windows')
        worldbox((x,y,front-.03),(.13,h,.06),'trim','exterior_buildings')
    # Actual bent silhouette palms at two depths, tapering trunk geometries
    # and segmented fronds. No camera-facing sprites or alpha texture.
    for p,(x,z,height) in enumerate([(-12.1,-12.7,6.5),(-6.7,-14.4,6.0),(-.8,-12.9,6.3),(5.4,-15.4,6.9),(12.1,-12.6,6.2)]):
        base=V([x,-3,z]);segments=5;ring=9
        def trunkpos(t):return base+V([.30*t*t*(1 if p%2==0 else -1),height*t,.20*t*t])
        for i in range(segments):
            t0=i/segments;t1=(i+1)/segments;r0=.17-.08*t0;r1=.17-.08*t1
            for j in range(ring):
                a=2*math.pi*j/ring;b=2*math.pi*(j+1)/ring
                pa=V([math.cos(a),0,math.sin(a)]);pb=V([math.cos(b),0,math.sin(b)])
                quad_points([trunkpos(t1)+pb*r1,trunkpos(t0)+pb*r0,trunkpos(t0)+pa*r0,trunkpos(t1)+pa*r1],'trunk','exterior_palms')
        crown=trunkpos(1)
        for k in range(8):
            angle=2*math.pi*k/8+p*.7; axis=V([math.cos(angle),0,math.sin(angle)])
            sideways=V([-axis[2],0,axis[0]]); length=1.95+.35*math.sin(k*4+p)
            for i in range(6):
                def section(t):
                    mid=crown+axis*length*t+V([0,.58*math.sin(math.pi*t)-.54*t*t,0])
                    width=(.015+.27*math.sin(math.pi*t))*(1-.65*t)
                    ridge=mid+V([0,.065*math.sin(math.pi*t),0])
                    return ridge,mid-sideways*width,mid+sideways*width
                a,b,c=section(i/6);d,e,f=section((i+1)/6)
                quad_points([a,d,e,b],'palmshade' if k%2==0 else 'palmlight','exterior_palms')
                quad_points([c,f,d,a],'palmlight' if k%2==0 else 'palmshade','exterior_palms')
    worldbox((0,-3.09,-20),(42,.18,26),'ground','exterior_ground')

def glb_bytes():
    P=np.asarray(verts,dtype='<f4');N=np.asarray(normals,dtype='<f4');U=np.asarray(uv,dtype='<f4');I=np.asarray(indices,dtype='<u4')
    assert len(P)==len(N)==len(U) and len(I)%3==0 and len(I)//3<5500
    assert np.isfinite(P).all() and np.isfinite(U).all() and np.isfinite(N).all()
    assert np.allclose(np.linalg.norm(N,axis=1),1,atol=1e-5) and U.min()>0 and U.max()<1
    b=bytearray();views=[];acc=[]
    def view(data,target=None):
        while len(b)%4:b.append(0)
        offset=len(b);b.extend(data);v={'buffer':0,'byteOffset':offset,'byteLength':len(data)}
        if target:v['target']=target
        views.append(v);return len(views)-1
    def accessor(arr,kind,component,target):
        a={'bufferView':view(arr.tobytes(),target),'componentType':component,'count':len(arr),'type':kind}
        if kind=='VEC3' and len(acc)==0:a['min']=arr.min(axis=0).tolist();a['max']=arr.max(axis=0).tolist()
        acc.append(a);return len(acc)-1
    pa=accessor(P,'VEC3',5126,34962);na=accessor(N,'VEC3',5126,34962);ua=accessor(U,'VEC2',5126,34962);ia=accessor(I,'SCALAR',5125,34963)
    jpg=io.BytesIO();atlas.save(jpg,format='JPEG',quality=85,subsampling=0,optimize=True)
    texture_bytes=jpg.getvalue();assert len(texture_bytes)<750000
    img=view(texture_bytes)
    while len(b)%4:b.append(0)
    g={'asset':{'version':'2.0','generator':'Dexter original V14 apartment visual atlas; public-domain Met artworks'},
       'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':'ApartmentLoungeDressing','mesh':0}],
       'meshes':[{'name':'ApartmentLoungeDressing','primitives':[{'attributes':{'POSITION':pa,'NORMAL':na,'TEXCOORD_0':ua},'indices':ia,'material':0,'mode':4}]}],
       'materials':[{'name':'Coastal residential atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0,'roughnessFactor':.92},'doubleSided':True,'alphaMode':'OPAQUE'}],
       'textures':[{'sampler':0,'source':0}],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}],
       'images':[{'bufferView':img,'mimeType':'image/jpeg'}],'buffers':[{'byteLength':len(b)}],'bufferViews':views,'accessors':acc}
    tx=json.dumps(g,ensure_ascii=True,separators=(',',':')).encode()
    while len(tx)%4:tx+=b' '
    data=struct.pack('<4sII',b'glTF',2,12+8+len(tx)+8+len(b))+struct.pack('<II',len(tx),0x4e4f534a)+tx+struct.pack('<II',len(b),0x004e4942)+b
    manifest={'schema':1,'runtime_id':'apartment_lounge_dressing','file':'apartment_lounge_dressing.glb','scopes':['apartment'],
      'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest(),'triangles':len(I)//3,
      'vertices':len(P),'material_surfaces':1,'atlas_bytes':len(texture_bytes),'atlas_size':[D,D],
      'bounds_min':P.min(axis=0).tolist(),'bounds_max':P.max(axis=0).tolist(),'region_triangles':regions,
      'material':'opaque; one existing shade-family albedo texture, roughness .92, metallic0, double-sided',
      'sources':source_records,'provenance':'Original visual-only geometry and procedural atlas swatches/screen; imported Met OA public-domain artworks and existing CC0 tinted plaster',
      'license':'CC0-1.0 except public-domain museum sources (also unrestricted Met Open Access)'}
    return data,manifest

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--output',type=Path,default=DEST);p.add_argument('--preview',type=Path);args=p.parse_args()
    build_atlas();make_geometry();data,manifest=glb_bytes()
    args.output.mkdir(parents=True,exist_ok=True)
    (args.output/'apartment_lounge_dressing.glb').write_bytes(data)
    (args.output/'v14-dressing.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf8')
    if args.preview:atlas.save(args.preview)
    print(json.dumps({k:manifest[k] for k in ['bytes','sha256','vertices','triangles','material_surfaces','atlas_bytes','bounds_min','bounds_max','region_triangles']},indent=2))
