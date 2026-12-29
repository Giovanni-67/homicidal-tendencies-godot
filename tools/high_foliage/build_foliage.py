# Offline only. Source files are the bounded, MD5/SHA256-checked originals
# described in the accompanying provenance; no network or GPU is used here.
import bpy, math, json, struct, random, sys
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi
ROOT=Path(__file__).resolve().parents[2]
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
if len(args) not in (1,2): raise SystemExit('Usage: blender -b --python tools/high_foliage/build_foliage.py -- SOURCE_DIRECTORY [OUTPUT_DIRECTORY]')
SRC=Path(args[0]).resolve()
OUT=Path(args[1]).resolve() if len(args)==2 else ROOT/'art-source/high_detail/wetland'
OUT.mkdir(parents=True,exist_ok=True)
def clear():
 bpy.ops.wm.read_factory_settings(use_empty=True)
def mesh_objects():return [o for o in bpy.context.scene.objects if o.type=='MESH']
def active(o):
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
def flatten(o):
 mat=o.matrix_world.copy();o.parent=None;o.matrix_world=mat
 active(o);bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
def bounds(objs):
 pts=[o.matrix_world@v.co for o in objs for v in o.data.vertices]
 lo=Vector(min(p[i] for p in pts) for i in range(3)); hi=Vector(max(p[i] for p in pts) for i in range(3));return lo,hi
def normalize(objs,wide=1):
 lo,hi=bounds(objs);h=hi.z-lo.z;c=(lo+hi)*.5
 for o in objs:
  flatten(o)
  for v in o.data.vertices:v.co=Vector(((v.co.x-c.x)*wide/h,(v.co.y-c.y)*wide/h,(v.co.z-lo.z)/h))
def mat(name,color=(.22,.30,.15,1),rough=.82,base=None,normal=None,alpha=False,vertex=False):
 m=bpy.data.materials.new(name);m.diffuse_color=color;m.use_nodes=True
 nt=m.node_tree;nt.nodes.clear();bs=nt.nodes.new('ShaderNodeBsdfPrincipled');out=nt.nodes.new('ShaderNodeOutputMaterial');nt.links.new(bs.outputs['BSDF'],out.inputs['Surface']);bs.inputs['Base Color'].default_value=color;bs.inputs['Roughness'].default_value=rough;bs.inputs['Specular IOR Level'].default_value=.22
 if base:
  image=bpy.data.images.load(str(base),check_existing=True);image.pack()
  n=nt.nodes.new('ShaderNodeTexImage');n.image=image;nt.links.new(n.outputs['Color'],bs.inputs['Base Color'])
  if alpha:nt.links.new(n.outputs['Alpha'],bs.inputs['Alpha'])
 if normal:
  image=bpy.data.images.load(str(normal),check_existing=True);image.colorspace_settings.name='Non-Color';image.pack()
  t=nt.nodes.new('ShaderNodeTexImage');t.image=image;n=nt.nodes.new('ShaderNodeNormalMap');n.inputs['Strength'].default_value=.32;nt.links.new(t.outputs['Color'],n.inputs['Color']);nt.links.new(n.outputs['Normal'],bs.inputs['Normal'])
 if vertex:
  n=nt.nodes.new('ShaderNodeVertexColor');n.layer_name='Col';nt.links.new(n.outputs['Color'],bs.inputs['Base Color'])
 if alpha:m.surface_render_method='DITHERED'
 return m
def set_mat(o,m):
 o.data.materials.clear();o.data.materials.append(m)
 for p in o.data.polygons:p.material_index=0
def decimate(o,ratio):
 active(o);mod=o.modifiers.new('Bounded triangles','DECIMATE');mod.ratio=ratio;mod.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier=mod.name)
def tris(o):
 o.data.calc_loop_triangles();return len(o.data.loop_triangles)
def join(objs,name):
 bpy.ops.object.select_all(action='DESELECT')
 for o in objs:o.select_set(True)
 bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();o=bpy.context.object;o.name=name
 return o
def patch_glb(p):
 # Ensure no transparent blend layers: cutout texture assets use alpha-mask
 # (including correct shadow cutout) in every glTF-compliant runtime.
 b=p.read_bytes();length,kind=struct.unpack_from('<II',b,12);j=json.loads(b[20:20+length]);rest=b[20+length:]
 for m in j.get('materials',[]):
  n=m.get('name','')
  if n in ['Cypress foliage','Cypress moss','PH fern cutout']:
   m['alphaMode']='MASK';m['alphaCutoff']=.5;m['doubleSided']=True
  elif n=='Palm leaflets':m['doubleSided']=True
 new=json.dumps(j,separators=(',',':')).encode();new+=b' '*((-len(new))%4)
 p.write_bytes(struct.pack('<4sII',b'glTF',2,20+len(new)+len(rest))+struct.pack('<II',len(new),0x4e4f534a)+new+rest)
def export(name,budget,materials):
 objs=mesh_objects();n=sum(tris(o) for o in objs)
 assert n<=budget,(name,n,budget)
 joined=join(objs,name);actual=len(joined.data.materials)
 assert actual<=materials,(name,actual)
 bpy.ops.object.select_all(action='DESELECT');joined.select_set(True);bpy.context.view_layer.objects.active=joined
 p=OUT/(name+'.glb')
 bpy.ops.export_scene.gltf(filepath=str(p),export_format='GLB',use_selection=True,export_yup=True,export_image_format='AUTO',export_texcoords=True,export_normals=True,export_materials='EXPORT',export_animations=False,export_cameras=False,export_lights=False)
 patch_glb(p);print('PACK',name,'tris',n,'slots',actual,'bytes',p.stat().st_size,'bounds',bounds([joined]))
def cypress():
 clear();bpy.ops.import_scene.gltf(filepath=str(SRC/'bald-cypress-lod2.glb'))
 decoded=SRC/'cypress-decoded'
 bark=mat('Cypress bark',rough=.88,base=decoded/'cypress_bark_color_256.png',normal=decoded/'cypress_bark_normal_256.png')
 foliage=mat('Cypress foliage',rough=.8,base=decoded/'cypress_leaves_color_512.png',normal=decoded/'cypress_leaves_normal.png',alpha=True)
 moss=mat('Cypress moss',rough=.91,base=decoded/'bald_moss_color_1024_256.png',alpha=True)
 survivors=[]
 for o in mesh_objects():
  if o.name.startswith('knees'):bpy.data.objects.remove(o,do_unlink=True);continue
  flatten(o)
  if o.name.startswith('branches'):set_mat(o,bark);decimate(o,.70)
  elif o.name.startswith('leaves'):set_mat(o,foliage);decimate(o,.72)
  elif o.name.startswith('moss'):set_mat(o,moss);decimate(o,.44)
  elif o.name.startswith('trunk'):set_mat(o,bark)
  else:raise ValueError(o.name)
  survivors.append(o)
 normalize(survivors,.73)
 export('tree_oak_soft',5000,3)
def bush():
 clear();bpy.ops.import_scene.gltf(filepath=str(SRC/'fern_02/fern_02_1k.gltf'))
 plants=[]
 for o in mesh_objects():
  if o.name.startswith('fern_02_a'):plants.append(o)
  else:bpy.data.objects.remove(o,do_unlink=True)
 assert len(plants)==1
 fern=plants[0];flatten(fern)
 m=mat('PH fern cutout',rough=.83,base=SRC/'prepared-textures/fern_02_rgba.png',normal=SRC/'prepared-textures/fern_02_normal.jpg',alpha=True)
 set_mat(fern,m)
 # Denser botanical silhouette from the same actual CC0 scan, with a
 # younger shorter clump instead of the original angular low plant core.
 # Collision is owned by the existing scene, not these decorative meshes.
 juvenile=fern.copy();juvenile.data=fern.data.copy();bpy.context.collection.objects.link(juvenile);juvenile.name="Fern young growth"
 decimate(fern,.66);normalize([fern],.85)
 decimate(juvenile,.18);normalize([juvenile],.85)
 angle=math.radians(137);cs=math.cos(angle);sn=math.sin(angle)
 for v in juvenile.data.vertices:
  x,y,z=v.co
  v.co=Vector((.78*(cs*x-sn*y)-.09,.78*(sn*x+cs*y)+.07,z*.59))
 normalize([fern,juvenile])
 # Four tiny, opaque three-sided basal stems connect the scanned cutout
 # cluster to the ground; no new geometry changes the collider.
 stem_mat=mat('Fern basal stems',(.033,.073,.021,1),rough=.95)
 v=[];f=[]
 for cx,cy,dx,dy,h in [(0,0,.025,-.06,.25),(.04,.025,.10,.015,.19),(-.07,.05,-.13,.08,.21),(-.04,.09,-.015,.13,.13)]:
  k=len(v)
  for x,y,z,r in [(cx,cy,0,.012),(cx+dx,cy+dy,h,.004)]:
   for i in range(3):
    a=2*pi*i/3;v.append((x+cos(a)*r,y+sin(a)*r,z))
  for i in range(3):f.append((k+i,k+(i+1)%3,k+3+(i+1)%3,k+3+i))
  f.extend([(k,k+2,k+1),(k+3,k+4,k+5)])
 from_data('Fern grounded stems',v,f,stem_mat)
 for o in list(bpy.context.scene.objects):
  if o.type!='MESH':bpy.data.objects.remove(o,do_unlink=True)
 export('plant_bushDetailed',700,2)
def from_data(name,verts,faces,material,colors=None,uvs=None):
 data=bpy.data.meshes.new(name);data.from_pydata(verts,[],faces);data.update();o=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(o);data.materials.append(material)
 if uvs:
  layer=data.uv_layers.new(name='UVMap')
  for poly in data.polygons:
   for k,i in enumerate(poly.loop_indices):layer.data[i].uv=uvs[poly.index][k]
 if colors:
  c=data.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='POINT');data.color_attributes.active_color=c
  for i,col in enumerate(colors):c.data[i].color=col
 return o
def palm():
 clear();rng=random.Random(9016)
 bark=mat('CC0 palm bark',rough=.88,base=SRC/'prepared-textures/palm_bark.jpg')
 leaf=mat('Palm leaflets',color=(.07,.22,.025,1),rough=.72,vertex=True)
 # Authored palm proportions preserve the source terrain layout and slim
 # collision-sized trunk. Short ringed bark fronds use no physics geometry.
 v=[];f=[];uv=[];rings=32;sides=14;trunkH=.80
 def center(t):return Vector((.027*t*t-.009*t,.016*t*t,trunkH*t))
 for i in range(rings+1):
  t=i/rings;c=center(t);radius=.028+.008*(1-t)+.007*math.exp(-t*22)
  radius*=1+(.03 if i%3==0 else -.015)
  for k in range(sides):
   a=2*pi*k/sides;v.append(tuple(c+Vector((radius*cos(a),radius*sin(a),0))))
 for i in range(rings):
  for k in range(sides):
   j=(k+1)%sides;f.append((i*sides+k,i*sides+j,(i+1)*sides+j,(i+1)*sides+k))
   uv.append(((k/sides,i/rings*2.5),((k+1)/sides,i/rings*2.5),((k+1)/sides,(i+1)/rings*2.5),(k/sides,(i+1)/rings*2.5)))
 trunk=from_data('Palm ringed trunk',v,f,bark,uvs=uv)
 for p in trunk.data.polygons:p.use_smooth=True
 v=[];f=[];col=[]
 def add(p,c):v.append(tuple(p));col.append(c);return len(v)-1
 crown=center(1)
 fronds=18;segments=14
 for i in range(fronds):
  theta=i*2.399963229728653+rng.uniform(-.13,.13);dr=Vector((cos(theta),sin(theta),0));side=Vector((-sin(theta),cos(theta),0));tier=i%3
  L=[.39,.35,.29][tier]*rng.uniform(.93,1.08);rise=[.085,.13,.19][tier]*rng.uniform(.92,1.12);drop=[.15,.09,.035][tier]*rng.uniform(.90,1.15)
  base=crown+dr*.012+Vector((0,0,(tier-1)*.012))
  def point(t):return base+dr*(L*t)+Vector((0,0,rise*sin(pi*t*.95)-drop*t*t))
  # slender organic midrib rather than a solid radial wedge
  stemTone=(.105,.16,.037,1)
  first=len(v)
  for k in range(9):
   t=k/8;wide=.0038*(1-.80*t);p=point(t)
   add(p-side*wide,stemTone);add(p+side*wide,stemTone)
  for k in range(8):f.append((first+k*2,first+k*2+1,first+k*2+3,first+k*2+2))
  for k in range(segments):
   t=.12+.81*k/(segments-1);p=point(t)
   spread=.111*max(.03,sin(pi*(t*.91+.02)))**.75*(1-.29*t)
   for sign in [-1,1]:
    # Slightly asymmetric leaflet blades, folded at their center vein.
    dx=side*sign*spread*rng.uniform(.87,1.10)+dr*(spread*(.52+.25*t))
    tip=p+dx+Vector((0,0,-.044*sin(pi*t)*(.8+.3*t)))
    mid=p+dx*.49+Vector((0,0,-.011))
    axial=dr*(.0078*(1-.45*t));smooth=mid+Vector((0,0,.0045))
    shade=rng.uniform(.78,1.20)*(1-.13*(tier==0))
    dark=(.037*shade,.125*shade,.018*shade,1);green=(.077*shade,.215*shade,.035*shade,1);light=(.105*shade,.259*shade,.043*shade,1)
    pts=[add(p,dark),add(mid-axial,green),add(smooth,light),add(mid+axial,green),add(tip,green)]
    f.extend([(pts[0],pts[1],pts[2]),(pts[0],pts[2],pts[3]),(pts[1],pts[4],pts[2]),(pts[2],pts[4],pts[3])])
 # Compact bent rachises and narrow leaflets are opaque mesh, not billboards.
 leaves=from_data('Palm crown varied leaflets',v,f,leaf,colors=col)
 normalize(mesh_objects(),.88)
 export('tree_palmDetailedTall',5000,2)
if __name__=='__main__':
 cypress();bush();palm()
