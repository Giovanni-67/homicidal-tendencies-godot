extends SceneTree
var failures:=0
const SPECS=[["bookcaseOpen",2600,1],["books",1450,1],["lampRoundTable",1000,3],["lampRoundFloor",1000,3]]
func _initialize():
 call_deferred("verify")
func check(ok:bool,note:String) -> void:
 if not ok:failures+=1;push_error(note)
func load_glb(path:String) -> Node3D:
 var d:=GLTFDocument.new();var s:=GLTFState.new()
 if d.append_from_file(path,s)!=OK:return null
 var n:=d.generate_scene(s) as Node3D
 if n!=null:root.add_child(n)
 return n
func inspect_scene(scene:Node3D) -> Dictionary:
 var b:=AABB();var first:=true;var count:=0;var tris:=0;var textures:=0
 var meshes:=scene.find_children("*","MeshInstance3D",true,false)
 for mesh:MeshInstance3D in meshes:
  var t:=scene.global_transform.affine_inverse()*mesh.global_transform
  var a:=t*mesh.get_aabb()
  b=a if first else b.merge(a);first=false
  for i in range(mesh.mesh.get_surface_count()):
   var ar:Array=mesh.mesh.surface_get_arrays(i)
   var idx:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   var points:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
   tris+=(idx.size() if idx.size()>0 else points.size())/3
   count+=1
   var material:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
   if material!=null and material.albedo_texture!=null:textures+=1
 return {"box":b,"surfaces":count,"tris":tris,"textures":textures}
func inside_shelf(scene:Node3D,point:Vector3)->bool:
 for mesh:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
  for i in range(mesh.mesh.get_surface_count()):
   var a:Array=mesh.mesh.surface_get_arrays(i)
   var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   var total:=idx.size() if idx.size()>0 else points.size()
   for k in range(0,total,3):
    var p0:=mesh.to_global(points[idx[k] if idx.size()>0 else k])
    var p1:=mesh.to_global(points[idx[k+1] if idx.size()>0 else k+1])
    var p2:=mesh.to_global(points[idx[k+2] if idx.size()>0 else k+2])
    if absf(p0.y-point.y)>.0002 or absf(p1.y-point.y)>.0002 or absf(p2.y-point.y)>.0002:continue
    if Geometry2D.point_is_inside_triangle(Vector2(point.x,point.z),Vector2(p0.x,p0.z),Vector2(p1.x,p1.z),Vector2(p2.x,p2.z)):return true
 return false
func verify()->void:
 var args:=OS.get_cmdline_user_args()
 var folder:=args[0] if args.size()>0 else "res://art-source/high_detail/apartment"
 for spec in SPECS:
  var id:String=spec[0]
  var low:=load_glb("res://assets/props/furniture/"+id+".glb")
  var high:=load_glb(folder+"/"+id+".glb")
  check(low!=null and high!=null,id+" raw GLTFDocument import")
  if low==null or high==null:continue
  var l:=inspect_scene(low);var h:=inspect_scene(high)
  var lb:AABB=l.box;var hb:AABB=h.box
  check(lb.position.distance_to(hb.position)<.0002 and lb.end.distance_to(hb.end)<.0002,id+" raw old placement envelope preserved")
  check(h.tris>0 and h.tris<=spec[1] and h.surfaces<=spec[2] and h.textures>0,id+" high geometry/material/texture budget")
  check(high.find_children("*","CollisionObject3D",true,false).is_empty() and high.find_children("*","AnimationPlayer",true,false).is_empty(),id+" no collisions or animation in visual-only source")
  if id=="bookcaseOpen":
   for y in [.13,.37,.61,.85]:
    for x in [.11,.20,.29]:
     for z in [-.08,-.125,-.17]:
      var p:=Vector3(x,y,z)
      check(inside_shelf(low,p) and inside_shelf(high,p),"Actual shelf top must support existing binder/book position "+str(p))
  for visual:MeshInstance3D in high.find_children("*","MeshInstance3D",true,false):
   for i in range(visual.mesh.get_surface_count()):
    var finish:=visual.mesh.surface_get_material(i) as StandardMaterial3D
    check(finish!=null and finish.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,id+" all materials opaque")
  print(id," Low=",l," High=",h)
  root.remove_child(low);low.free();root.remove_child(high);high.free()
 print("RAW INTERIOR CONTACT/BUDGET ", "PASS" if failures==0 else "FAIL"," failures ",failures)
 quit(0 if failures==0 else 1)
