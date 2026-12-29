# Bounded offline High furniture variants; actual CC0 scan maps are in the
# prepared directory, original CC0 furniture dimensions are authoritative.
import bpy,bmesh,math,sys
from pathlib import Path
from mathutils import Vector,Matrix
from math import pi,cos,sin
ROOT=Path(__file__).resolve().parents[2]
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
SRC=Path(args[0]).resolve() if args else (ROOT/'.playtest/sources').resolve()
OUT=Path(args[1]).resolve() if len(args)>1 else ROOT/'art-source/high_detail/apartment'
OUT.mkdir(parents=True,exist_ok=True)
POLY=SRC/"prepared"
IDS=['bookcaseOpen','books','lampRoundTable','lampRoundFloor']
def clear():bpy.ops.wm.read_factory_settings(use_empty=True)
def meshes():return [o for o in bpy.context.scene.objects if o.type=='MESH']
def active(o):
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
def flatten(o):
 mat=o.matrix_world.copy();o.parent=None;o.matrix_world=mat
 active(o);bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
def bounds(objs):
 pts=[o.matrix_world@v.co for o in objs for v in o.data.vertices]
 return (Vector(tuple(min(p[i] for p in pts) for i in range(3))),Vector(tuple(max(p[i] for p in pts) for i in range(3))))
def load_low(id):
 bpy.ops.import_scene.gltf(filepath=str(ROOT/'assets/props/furniture'/f'{id}.glb'))
 for o in meshes():flatten(o)
 for o in list(bpy.context.scene.objects):
  if o.type!='MESH':bpy.data.objects.remove(o,do_unlink=True)
 return meshes()
def resize_to(objs,target):
 lo,hi=bounds(objs);a,b=target;scale=Vector(tuple((b[i]-a[i])/(hi[i]-lo[i]) for i in range(3)))
 for o in objs:
  flatten(o)
  for v in o.data.vertices:v.co=Vector(tuple(a[i]+(v.co[i]-lo[i])*scale[i] for i in range(3)))
def mat(name,color=(.35,.3,.22,1),rough=.82,metal=0,base=None,normal=None,emission=0):
 m=bpy.data.materials.new(name);m.diffuse_color=color;m.use_nodes=True
 nt=m.node_tree;nt.nodes.clear();b=nt.nodes.new("ShaderNodeBsdfPrincipled");out=nt.nodes.new("ShaderNodeOutputMaterial");nt.links.new(b.outputs["BSDF"],out.inputs["Surface"])
 b.inputs["Base Color"].default_value=color;b.inputs["Roughness"].default_value=rough;b.inputs["Metallic"].default_value=metal;b.inputs["Specular IOR Level"].default_value=.25
 if base:
  im=bpy.data.images.load(str(base),check_existing=True);im.pack();n=nt.nodes.new("ShaderNodeTexImage");n.image=im;nt.links.new(n.outputs["Color"],b.inputs["Base Color"])
 if normal:
  im=bpy.data.images.load(str(normal),check_existing=True);im.colorspace_settings.name='Non-Color';im.pack()
  n=nt.nodes.new("ShaderNodeTexImage");n.image=im;nm=nt.nodes.new("ShaderNodeNormalMap");nm.inputs["Strength"].default_value=.26;nt.links.new(n.outputs["Color"],nm.inputs["Color"]);nt.links.new(nm.outputs["Normal"],b.inputs["Normal"])
 if emission:
  b.inputs["Emission Color"].default_value=(.83,.68,.42,1);b.inputs["Emission Strength"].default_value=emission
 return m
def assign(o,m):
 o.data.materials.clear();o.data.materials.append(m)
 for p in o.data.polygons:p.material_index=0
def uv_layer(o):
 return o.data.uv_layers.active or o.data.uv_layers.new(name="UVMap")
def bevel(o,width,segments=1):
 active(o);mod=o.modifiers.new("Furniture edge break","BEVEL");mod.width=width;mod.segments=segments;mod.limit_method='ANGLE';mod.angle_limit=math.radians(35);mod.affect='EDGES'
 bpy.ops.object.modifier_apply(modifier=mod.name)
def export(id,budget,mats,targets):
 objs=meshes();lo,hi=bounds(objs)
 assert all(abs(lo[i]-targets[0][i])<1e-5 and abs(hi[i]-targets[1][i])<1e-5 for i in range(3)),(id,lo[:],hi[:],targets)
 bpy.ops.object.select_all(action='DESELECT')
 for o in objs:o.select_set(True)
 bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();o=bpy.context.object;o.name=id;active(o)
 o.data.calc_loop_triangles();count=len(o.data.loop_triangles);n=len(o.data.materials)
 assert count<=budget and n<=mats,(id,count,n,budget,mats)
 path=OUT/f'{id}.glb'
 bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_yup=True,export_image_format='AUTO',export_texcoords=True,export_normals=True,export_materials='EXPORT',export_animations=False,export_cameras=False,export_lights=False)
 print('PACK',id,'triangles',count,'materials',n,'bytes',path.stat().st_size,'bounds',lo[:],hi[:])
 return path
def bookcase():
 clear();objs=load_low('bookcaseOpen');target=bounds(objs)
 wood=mat("CC0 oak veneer",rough=.66,base=POLY/'oak.jpg',normal=POLY/'oak-normal.jpg')
 for o in objs:
  # Join coincident edge vertices but preserve exactly the existing shelf
  # planes (.13/.37/.61/.85) and outer dimensions. Bevel only sharp edges.
  bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000005);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(o.data);bm.free();o.data.update()
  assign(o,wood);bevel(o,.00125,2)
  uv=uv_layer(o)
  for face in o.data.polygons:
   v=[o.data.vertices[i].co for i in face.vertices]
   ext=[max(p[j] for p in v)-min(p[j] for p in v) for j in range(3)]
   n=face.normal
   # Orient the real vertical-grain scan vertically on uprights, along
   # the long horizontal boards on shelves and crosspieces.
   vertical=abs(n.z)<.65 and ext[2]>max(ext[0],ext[1])*.75
   for k,i in enumerate(face.loop_indices):
    p=v[k]
    if vertical: u=(p.x+p.y*.79)/.43;vv=p.z/.90
    elif abs(n.z)>.65:u=p.y/.45;vv=p.x/.65
    else:u=p.z/.35;vv=p.x/.65+p.y*.4
    uv.data[i].uv=(u,vv)
 # The original planar shelf contact remains, including current binder and
 # home basket supports. Bevel extrema should not change the raw bounds.
 lo,hi=bounds(objs)
 if any(abs(lo[i]-target[0][i])>1e-6 or abs(hi[i]-target[1][i])>1e-6 for i in range(3)):resize_to(objs,target)
 export('bookcaseOpen',2600,1,target)
def tile_uv(index,u,v):
 col=index%4;row=index//4;pad=.025
 return ((col+pad+(1-2*pad)*max(0,min(1,u)))/4,1-(row+1-pad-(1-2*pad)*max(0,min(1,v)))/4)
def box_obj(name,center,size,finish,cover,spine=None,bevel_width=.00055):
 bpy.ops.mesh.primitive_cube_add(size=1,location=center);o=bpy.context.object;o.name=name;o.scale=size
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 assign(o,finish)
 if bevel_width:bevel(o,bevel_width,1)
 uv=uv_layer(o)
 for f in o.data.polygons:
  n=f.normal;axis=max(range(3),key=lambda i:abs(n[i]));tile=spine if spine is not None and axis==1 and n.y>.65 else cover
  for k,j in enumerate(f.loop_indices):
   p=o.data.vertices[f.vertices[k]].co
   if axis==0:u=p.y/size[1]+.5;v=p.z/size[2]+.5
   elif axis==1:u=.5-p.x/size[0] if spine is not None and n.y>.65 else p.x/size[0]+.5;v=p.z/size[2]+.5
   else:u=p.y/size[1]+.5;v=p.x/size[0]+.5
   uv.data[j].uv=tile_uv(tile,u,v)
 return o
def books():
 clear();old=load_low('books');target=bounds(old);clear()
 m=mat("CC0 woven book cloth and real pages atlas",rough=.84,base=POLY/'book-atlas.jpg',normal=POLY/'book-atlas-normal.jpg')
 # Five visibly separate hardbound reference volumes. The first leans subtly
 # outward, but every volume has an actual bottom contact and stays within
 # the exact old book group's outer bounds/height.
 dimensions=[(.026,.080,.100),(.025,.086,.096),(.024,.079,.087),(.026,.091,.1008),(.025,.088,.093)]
 left=0
 for i,(w,d,h) in enumerate(dimensions):
  x=left+w*.5;y=.04725;pieces=[];t=.002;sp=.0042
  # A stack of actual page texture between the two separate front/back boards.
  pieces.append(box_obj(f"Volume{i+1}Pages",(x,y-.002,h*.5),(w-2*t,d-sp-.003,h-.004),m,10,bevel_width=.00045))
  for q in [-1,1]:
   pieces.append(box_obj(f"Volume{i+1}Cover",(x+q*(w*.5-t*.5),y,h*.5),(t,d,h),m,i,bevel_width=.0004))
  pieces.append(box_obj(f"Volume{i+1}Spine",(x,y+d*.5-sp*.5,h*.5),(w,sp,h),m,i,spine=5+i,bevel_width=.00085))
  if i==0:
   pivot=Vector((x,y,0));rot=Matrix.Rotation(math.radians(-8),3,'Y')
   for o in pieces:
    flatten(o)
    for v in o.data.vertices:v.co=pivot+rot@(v.co-pivot)
   lo,hi=bounds(pieces)
   for o in pieces:
    for v in o.data.vertices:v.co.z-=lo.z
  else:
   for o in pieces:flatten(o)
  left+=w+.0025
 resize_to(meshes(),target)
 export('books',1450,1,target)
def lathe(name,profile,finish,segments=24,center=(.06,.06),closed=False,cap=True,repeat=1):
 v=[];f=[];uvs=[]
 for z,rx,ry in profile:
  for k in range(segments):
   angle=2*pi*k/segments;v.append((center[0]+rx*cos(angle),center[1]+ry*sin(angle),z))
 n=len(profile)
 for i in range(n if closed else n-1):
  j=(i+1)%n
  for k in range(segments):
   h=(k+1)%segments
   f.append((i*segments+k,i*segments+h,j*segments+h,j*segments+k))
   u0=k/segments*repeat;u1=(k+1)/segments*repeat
   v0=i/(n if closed else n-1);v1=(i+1)/(n if closed else n-1)
   uvs.append(((u0,v0),(u1,v0),(u1,v1),(u0,v1)))
 if cap and not closed:
  for i in [0,n-1]:
   seq=list(range(i*segments,(i+1)*segments))
   if i==0:seq.reverse()
   f.append(tuple(seq));uvs.append(tuple((.5+.5*cos(2*pi*(k%segments)/segments),.5+.5*sin(2*pi*(k%segments)/segments)) for k in seq))
 data=bpy.data.meshes.new(name);data.from_pydata(v,[],f);data.update()
 obj=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(obj);data.materials.append(finish)
 uv=data.uv_layers.new(name="UVMap")
 for p in data.polygons:
  p.use_smooth=len(p.vertices)==4
  for k,li in enumerate(p.loop_indices):uv.data[li].uv=uvs[p.index][k]
 # Recalculate orientable ring mesh normals.
 bm=bmesh.new();bm.from_mesh(data);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(data);bm.free();data.update()
 return obj
def lamp(id):
 clear();old=load_low(id);target=bounds(old);clear()
 height=target[1].z;low=height-.1785
 antique=mat('Satin dark bronze and aged metal',(.12,.105,.081,1),rough=.57,metal=.24)
 cloth=mat('Warm woven lamp shade',rough=.92,base=POLY/'shade.jpg',emission=.06)
 ceramic=mat('Warm matte inner socket',(.72,.61,.41,1),rough=.71,metal=0.0)
 # Weighted turned base, continuous rod and small holder at upper end.
 lathe('Weighted foot',[(0,.053,.053),(.002,.059,.059),(.005,.060,.060),(.010,.059,.059),(.014,.053,.053),(.017,.048,.048),(.018,.013,.013)],antique,16)
 lathe('Actual seated support and socket',[(.017,.012,.012),(.024,.012,.012),(.031,.007,.007),(low+.019,.006,.006),(low+.024,.013,.013),(low+.054,.013,.013),(low+.059,.010,.010),(low+.079,.010,.010)],antique,12)
 # Cloth shade is a real thin shell, not a single solid floating cone.
 # Oval envelope exactly matches the old low model. Top narrowed; bottom
 # rim and interior wall are connected around both natural openings.
 rx=(target[1].x-target[0].x)/2;ry=(target[1].y-target[0].y)/2
 lathe('Woven tapered shade',[(low,rx,ry),(low+.004,rx-.0005,ry-.0005),(height-.003,rx*.74,ry*.74),(height,rx*.73,ry*.73),(height,rx*.73-.0015,ry*.73-.0015),(low+.001,rx-.0015,ry-.0015)],cloth,24,closed=True,cap=False,repeat=2.5)
 # Fine metal bottom/top binding restores a visible physical edge and a
 # socket bulb is inside the shade, no new actual light or alpha pass.
 lathe('Shade lower binding',[(low,rx-.001,ry-.001),(low+.003,rx-.001,ry-.001),(low+.003,rx-.003,ry-.003),(low,rx-.003,ry-.003)],antique,16,closed=True,cap=False)
 lathe('Matte bulb',[(low+.065,.010,.010),(low+.072,.017,.017),(low+.09,.018,.018),(low+.107,.014,.014),(low+.113,.006,.006)],ceramic,12)
 resize_to(meshes(),target)
 export(id,1000,3,target)
if __name__=='__main__':
 bookcase();books();lamp('lampRoundTable');lamp('lampRoundFloor')
