# Offline deterministic Low marsh foliage build. Reuses only pinned CC0 V7 artist-derived GLBs, no network.
import bpy, math, sys, json, struct, random, hashlib
from mathutils import Vector
from pathlib import Path
from math import sin,cos,pi
ROOT=Path(__file__).resolve().parents[1]; SRC=ROOT/'art-source/high_detail/wetland'
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
OUT=Path(args[0]).resolve() if args else ROOT/'.playtest/foliage-v10-rebuilt'; OUT.mkdir(parents=True,exist_ok=True)
REPORT={}

def active(o):
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o

def assets(name):
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(SRC/(name+'.glb')))
 o=next(o for o in bpy.context.scene.objects if o.type=='MESH')
 mat=o.matrix_world.copy();o.parent=None;o.matrix_world=mat;active(o);bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
 for x in list(bpy.context.scene.objects):
  if x!=o:bpy.data.objects.remove(x,do_unlink=True)
 return o

def tris(o):o.data.calc_loop_triangles();return len(o.data.loop_triangles)
def bounds(objs):
 pts=[o.matrix_world@v.co for o in objs for v in o.data.vertices];return Vector(min(p[i] for p in pts) for i in range(3)),Vector(max(p[i] for p in pts) for i in range(3))

def simplemat(name, source=None, size=0, alpha=False, vertex=False,color=(1,1,1,1)):
 m=bpy.data.materials.new(name);m.use_nodes=True;ns=m.node_tree.nodes;ns.clear();ln=m.node_tree.links;bs=ns.new('ShaderNodeBsdfPrincipled');output=ns.new('ShaderNodeOutputMaterial');ln.new(bs.outputs['BSDF'],output.inputs['Surface']);bs.inputs['Base Color'].default_value=color;bs.inputs['Roughness'].default_value=.96;bs.inputs['Specular IOR Level'].default_value=.08
 if source is not None:
  # Source artist maps remain unchanged; low-only resizing removes normals and excess texel density.
  im=source.copy();im.name=name+' color';w,h=map(int,im.size);sc=min(1,size/max(w,h));im.scale(max(1,round(w*sc)),max(1,round(h*sc)));im.filepath_raw=str(OUT/(name.replace(' ','_')+'.png'));im.file_format='PNG';im.save();im=bpy.data.images.load(im.filepath_raw,check_existing=False);im.pack()
  n=ns.new('ShaderNodeTexImage');n.image=im;ln.new(n.outputs['Color'],bs.inputs['Base Color'])
  if alpha:ln.new(n.outputs['Alpha'],bs.inputs['Alpha']);m.surface_render_method='DITHERED'
 if vertex:
  n=ns.new('ShaderNodeVertexColor');n.layer_name='Col';ln.new(n.outputs['Color'],bs.inputs['Base Color'])
 return m

def srcimage(mat):return next((n.image for n in mat.node_tree.nodes if n.type=='TEX_IMAGE' and n.image and 'normal' not in n.image.name.lower()),None)

def decimate(o,ratio):
 active(o);mod=o.modifiers.new('Budget LOD','DECIMATE');mod.ratio=ratio;mod.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier=mod.name)

def export_file(name,objs):
 bpy.ops.object.select_all(action='DESELECT')
 for o in objs:o.select_set(True)
 bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();o=bpy.context.object;o.name=name
 out=OUT/(name+'.glb');bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_yup=True,export_normals=True,export_texcoords=True,export_materials='EXPORT',export_animations=False,export_cameras=False,export_lights=False)
 b=out.read_bytes();n,t=struct.unpack_from('<II',b,12);j=json.loads(b[20:20+n]);rest=b[20+n:]
 for m in j.get('materials',[]):
  mn=m.get('name','')
  if any(x in mn for x in ['cutout','Canopy foliage','Cypress impostor']):m['alphaMode']='MASK';m['alphaCutoff']=.38;m['doubleSided']=True
  if 'leaflets' in mn or 'blades' in mn:m['doubleSided']=True
 nb=json.dumps(j,separators=(',',':')).encode();nb+=b' '*((-len(nb))%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,20+len(nb)+len(rest))+struct.pack('<II',len(nb),0x4e4f534a)+nb+rest)
 lo,hi=bounds([o]);row=dict(bytes=out.stat().st_size,sha256=hashlib.sha256(out.read_bytes()).hexdigest(),triangles=tris(o),surfaces=len(o.data.materials),bounds=[list(lo),list(hi)]);REPORT[name]=row;print('RESULT',name,row,flush=True)

def low_mesh(name,target,recipes):
 o=assets(name);active(o);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.separate(type='MATERIAL');bpy.ops.object.mode_set(mode='OBJECT')
 survivors=[]
 for o in [a for a in bpy.context.scene.objects if a.type=='MESH']:
  used={p.material_index for p in o.data.polygons};assert len(used)==1
  orig=o.data.materials[next(iter(used))];n=orig.name;recipe=recipes[n]
  if recipe is None:bpy.data.objects.remove(o,do_unlink=True);continue
  label,size,alpha,ratio,vertex,color=recipe
  image=srcimage(orig) if size else None
  if size and not image:raise RuntimeError(n)
  # Preserve only the intended actual authored vertex color (not unused artist channels).
  if vertex:
   selected=o.data.color_attributes.get('Color');assert selected, n;selected.name='Col';o.data.color_attributes.active_color=selected
   for attr in list(o.data.color_attributes):
    if attr!=selected:o.data.color_attributes.remove(attr)
  else:
   for attr in list(o.data.color_attributes):o.data.color_attributes.remove(attr)
  m=simplemat(label,image,size,alpha,vertex,color)
  o.data.materials.clear();o.data.materials.append(m)
  for f in o.data.polygons:f.material_index=0
  before=tris(o);decimate(o,ratio);print('SIMPLIFY',target,n,before,tris(o),flush=True)
  survivors.append(o)
 export_file(target,survivors)

def plant_geometry(name,reeds):
 bpy.ops.wm.read_factory_settings(use_empty=True);rng=random.Random(4821 if reeds else 8191);verts=[];faces=[];col=[]
 count=9 if reeds else 10
 def add(p,c):verts.append(tuple(p));col.append(c);return len(verts)-1
 for i in range(count):
  a=i*2.399963+rng.uniform(-.16,.16);dr=Vector((cos(a),sin(a),0));side=Vector((-sin(a),cos(a),0));root=dr*rng.uniform(.018,.065);h=rng.uniform(.55,1.0);lean=rng.uniform(.12,.42) if reeds else rng.uniform(.25,.71);width=rng.uniform(.038,.068) if reeds else rng.uniform(.028,.060);steps=3
  first=len(verts)
  for j in range(steps+1):
   t=j/steps;point=root+dr*(lean*t**1.7)+Vector((0,0,h*(t-.21*t*t if not reeds else t-.08*t*t)))
   radius=width*(sin(pi*(.08+.9*t))**.65)*(.95-.65*t) if j<steps else .0003
   shade=rng.uniform(.90,1.10)*(0.72+.28*t);base=(.12*shade,.21*shade,.042*shade,1);ridge=(.18*shade,.30*shade,.065*shade,1)
   # Folded center rib gives a thin blade shape rather than a flat polygon slab.
   add(point-side*radius,base);add(point+Vector((0,0,.008*(1-t))),ridge);add(point+side*radius,base)
  for j in range(steps):
   k=first+j*3;faces.extend([(k,k+1,k+4,k+3),(k+1,k+2,k+5,k+4)])
  if reeds and i%4==0:
   # Small tapering seed spike, not a cuboid or triangular leaf slab.
   tip=root+dr*(lean)+Vector((0,0,h*.92));di=Vector((0,0,.095));k=len(verts)
   for t,r in [(0,.014),(.48,.020),(1,.0015)]:
    for s in range(5):
     theta=s*2*pi/5;add(tip+di*t+Vector((r*cos(theta),r*sin(theta),0)),(.22,.16,.07,1))
   for ring in range(2):
    for s in range(5):faces.append((k+ring*5+s,k+ring*5+(s+1)%5,k+(ring+1)*5+(s+1)%5,k+(ring+1)*5+s))
 data=bpy.data.meshes.new(name);data.from_pydata(verts,[],faces);data.update();o=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(o);m=simplemat('Marsh blades',vertex=True);o.data.materials.append(m);c=data.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='POINT');data.color_attributes.active_color=c
 for i,value in enumerate(col):c.data[i].color=value
 export_file(name,[o])

# Two actual distant canopy alternatives: geometric LOD and orthographic
# silhouettes baked from the same licensed, existing artist model.
def impostor():
 o=assets('tree_oak_soft');scene=bpy.context.scene;lo,hi=bounds([o]);h=hi.z-lo.z;center=(lo+hi)*.5;extent=max(hi.x-lo.x,hi.y-lo.y);halfwidth=extent*.74;fullheight=h*1.08
 scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=12;scene.cycles.use_denoising=True;scene.render.resolution_x=192;scene.render.resolution_y=288;scene.render.resolution_percentage=100;scene.render.film_transparent=True;scene.render.image_settings.file_format='PNG';scene.render.image_settings.color_mode='RGBA';scene.view_settings.view_transform='Standard';scene.view_settings.look='None';scene.view_settings.exposure=-.28
 world=bpy.data.worlds.new('Ambient');world.use_nodes=True;world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.74,.83,.88,1);world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.65;scene.world=world
 bpy.ops.object.light_add(type='SUN',rotation=(math.radians(27),math.radians(-29),math.radians(-24)));bpy.context.object.data.energy=1.65;bpy.context.object.data.angle=.14
 bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO';cam.data.ortho_scale=fullheight;# with 256:384 aspect width=.72 of height, generally >= actual silhouette
 images=[]
 for idx in range(3):
  a=idx*pi/3;cam.location=center+Vector((cos(a)*4,sin(a)*4,0));cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler();path=OUT/f'canopy_view_{idx}.png';scene.render.filepath=str(path);bpy.ops.render.render(write_still=True);images.append(path)
 bpy.ops.wm.read_factory_settings(use_empty=True)
 # Pack the three view cutouts into a single horizontal RGBA atlas. Guard
 # transparent borders of each source against mip bleed with 4 px padding.
 w,hpx=192,288;pad=4;aw=3*(w+pad*2);ah=hpx+2*pad
 atlas=bpy.data.images.new('Cypress silhouette atlas',width=aw,height=ah,alpha=True,float_buffer=False)
 import numpy as np
 pixels=np.zeros((ah,aw,4),dtype=np.float32)
 for idx,p in enumerate(images):
  image=bpy.data.images.load(str(p));arr=np.array(image.pixels[:],dtype=np.float32).reshape(hpx,w,4);pixels[pad:pad+hpx,idx*(w+2*pad)+pad:idx*(w+2*pad)+pad+w,:]=arr
 atlas.pixels.foreach_set(pixels.ravel());atlas.filepath_raw=str(OUT/'CypressImpostorAtlas.png');atlas.file_format='PNG';atlas.save();atlas.pack()
 m=simplemat('Cypress impostor',atlas,aw,True);verts=[];faces=[];uv=[];card_width=fullheight*w/hpx;z0=lo.z
 for idx in range(3):
  # Camera looked up radial vector; camera horizontal axis tangent; fixed
  # crossed view cards show plausible canopy volume from both travel paths.
  a=idx*pi/3;axis=Vector((-sin(a),cos(a),0));k=len(verts)
  for t,z in [(-.5,z0),(.5,z0),(.5,z0+h),(-.5,z0+h)]:verts.append(tuple(axis*(t*card_width)+Vector((0,0,z))))
  faces.append((k,k+1,k+2,k+3));left=(idx*(w+2*pad)+pad)/aw;right=left+w/aw;crop=(fullheight-h)*.5/fullheight;bottom=(pad+hpx*crop)/ah;top=(pad+hpx*(1-crop))/ah;uv.append(((right,bottom),(left,bottom),(left,top),(right,top)))
 data=bpy.data.meshes.new('Tree cards');data.from_pydata(verts,[],faces);data.update();obj=bpy.data.objects.new('Cross view silhouette',data);bpy.context.collection.objects.link(obj);obj.data.materials.append(m);layer=data.uv_layers.new(name='UVMap')
 for poly in data.polygons:
  for k,li in enumerate(poly.loop_indices):layer.data[li].uv=uv[poly.index][k]
 export_file('distant_cypress_cards',[obj])

CYP={
 'Cypress bark':('Canopy bark',128,False,.36,False,(1,1,1,1)),
 'Cypress foliage':('Canopy foliage cutout',256,True,.34,False,(1,1,1,1)),
 'Cypress moss':None}
FERN={'PH fern cutout':('Fern cutout',256,True,.44,False,(1,1,1,1)),'Fern basal stems':('Fern stems',0,False,1,False,(.033,.073,.021,1))}
PALM={'CC0 palm bark':('Palm bark low',256,False,.16,False,(1,1,1,1)),'Palm leaflets':('Palm leaflets low',0,False,.40,True,(1,1,1,1))}
low_mesh('tree_oak_soft','cypress_low',CYP);low_mesh('plant_bushDetailed','fern_low',FERN);low_mesh('tree_palmDetailedTall','palm_low',PALM);plant_geometry('marsh_grass',False);plant_geometry('marsh_reeds',True);impostor();(OUT/'build-metrics.json').write_text(json.dumps(REPORT,indent=2))
