extends SceneTree
func _initialize():
 call_deferred("verify")
func verify():
 var failures:=0
 var ids=[["tree_oak_soft",5000,3],["plant_bushDetailed",700,2],["tree_palmDetailedTall",5000,2]]
 for spec in ids:
  var d:=GLTFDocument.new()
  var state:=GLTFState.new()
  var path:="res://art-source/high_detail/wetland/"+str(spec[0])+".glb"
  var code:=d.append_from_file(path,state)
  if code!=OK:push_error("Import failed "+path+" "+str(code));failures+=1;continue
  var scene:=d.generate_scene(state)
  if not is_instance_valid(scene):push_error("No scene "+path);failures+=1;continue
  root.add_child(scene)
  var count:=0;var faces:=0;var mats:=0;var masks:=0;var textures:=0
  var bb:=AABB();var first:=true
  var meshes:=scene.find_children("*","MeshInstance3D",true,false)
  for mesh in meshes:
   var rel:Transform3D=scene.global_transform.affine_inverse()*mesh.global_transform
   var a:AABB=rel*mesh.get_aabb();bb=a if first else bb.merge(a);first=false
   for i in range(mesh.mesh.get_surface_count()):
    var arrays:Array=mesh.mesh.surface_get_arrays(i)
    var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
    var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
    faces+=idx.size()/3 if idx.size()>0 else vertices.size()/3
    count+=1
    var m:Material=mesh.mesh.surface_get_material(i)
    if m is StandardMaterial3D:
     mats+=1
     if m.albedo_texture:textures+=1
     if m.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:masks+=1
  print(spec[0]," actual triangles=",faces," surfaces=",count," materials=",mats," textures=",textures," masks=",masks," AABB=",bb)
  if faces<=0 or faces>spec[1] or count>spec[2] or count!=mats or textures<=0 or absf(bb.position.y)>.002 or absf(bb.size.y-1.0)>.002:failures+=1;push_error("Asset contract failed "+str(spec[0]))
  if not scene.find_children("*","CollisionObject3D",true,false).is_empty():failures+=1;push_error("Unexpected collider")
  if spec[0]!="tree_palmDetailedTall" and masks<=0:failures+=1;push_error("Missing support for photo cutout mask")
  var ld:=GLTFDocument.new()
  var ls:=GLTFState.new()
  if ld.append_from_file("res://assets/wetland/"+str(spec[0])+".glb",ls)!=OK:
   failures+=1;push_error("Low asset comparison unavailable "+str(spec[0]))
  else:
   var low_scene:=ld.generate_scene(ls)
   root.add_child(low_scene)
   var low_box:=AABB();var low_first:=true
   var low_meshes:=low_scene.find_children("*","MeshInstance3D",true,false)
   for low_mesh in low_meshes:
    var low_rel:Transform3D=low_scene.global_transform.affine_inverse()*low_mesh.global_transform
    var low_a:AABB=low_rel*low_mesh.get_aabb()
    low_box=low_a if low_first else low_box.merge(low_a);low_first=false
   print(spec[0]," original normalized horizontal width/depth=",low_box.size.x/low_box.size.y,",",low_box.size.z/low_box.size.y," vs High=",bb.size.x,",",bb.size.z)
   # Fine opaque leaves can extend past the old stylized envelope, but not
   # enough to obscure the unchanged walking path or obstruct interactions.
   if bb.size.x>1.3*low_box.size.x/low_box.size.y or bb.size.z>1.3*low_box.size.z/low_box.size.y:
    failures+=1;push_error("High canopy exceeds original envelope by >30% "+str(spec[0]))
   root.remove_child(low_scene);low_scene.free()
  root.remove_child(scene);scene.free()
 print("RAW HIGH FOLIAGE GLTF: ", "PASS" if failures==0 else "FAIL"," / failures ",failures)
 quit(0 if failures==0 else 1)
