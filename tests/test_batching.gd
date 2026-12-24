extends SceneTree
var failures:=0
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures+=1

func geometry(model: Node3D, visuals: Array) -> Dictionary:
	var result: Dictionary={}
	for visual in visuals:
		var transform: Transform3D=model.global_transform.affine_inverse()*visual.global_transform
		for surface in visual.mesh.get_surface_count():
			var mat: Material=visual.get_active_material(surface)
			var key:=mat.get_rid()
			if not result.has(key):result[key]={"vertices":[],"normals":[],"uv":[],"tangents":[]}
			var arrays: Array=visual.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var tangents: PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
			for i in (indices.size() if not indices.is_empty() else vertices.size()):
				var index:=indices[i] if not indices.is_empty() else i
				result[key].vertices.append(transform*vertices[index])
				result[key].normals.append((transform.basis*normals[index]).normalized())
				result[key].uv.append(uvs[index])
				if tangents.is_empty():result[key].tangents.append(Vector4.ZERO)
				else:
					var offset:=index*4
					var tangent: Vector3=(transform.basis*Vector3(tangents[offset],tangents[offset+1],tangents[offset+2])).normalized()
					result[key].tangents.append(Vector4(tangent.x,tangent.y,tangent.z,tangents[offset+3]))
	return result

func vertex_bounds(snapshot: Dictionary) -> AABB:
	var bounds:=AABB()
	var first:=true
	for key in snapshot:
		for vertex in snapshot[key].vertices:
			if first:bounds=AABB(vertex,Vector3.ZERO);first=false
			else:bounds=bounds.expand(vertex)
	return bounds

func check_geometry(model: Node3D, original: Array, compact: MeshInstance3D, label: String) -> void:
	var before:=geometry(model,original)
	var after:=geometry(model,[compact])
	check(before.size()==after.size(),label+" material count preserved")
	check(vertex_bounds(before).is_equal_approx(vertex_bounds(after)),label+" model-local AABB preserved")
	for key in before:
		if not after.has(key):check(false,label+" exact material resource preserved");continue
		var a: Dictionary=before[key]
		var b: Dictionary=after[key]
		if a.vertices.size()!=b.vertices.size():check(false,label+" triangle count preserved");continue
		var match_geometry:=true
		for i in a.vertices.size():
			if a.vertices[i].distance_to(b.vertices[i])>.0001 or a.normals[i].distance_to(b.normals[i])>.0011 or not a.uv[i].is_equal_approx(b.uv[i]) or a.tangents[i].distance_to(b.tangents[i])>.0011:
				match_geometry=false;break
		check(match_geometry,label+" indexed vertices, winding, normals, tangents and UVs preserved")

func inspect_compaction(prop: Node3D, expected_before: int, expected_after: int, label: String) -> MeshInstance3D:
	var model: Node3D=prop.get_child(0)
	var compact:=model.get_node_or_null("CompactOpaqueVisual") as MeshInstance3D
	if compact==null:
		check(false,label+" compact opaque visual missing")
		return null
	var original: Array=[]
	var surface_count:=0
	for visual in model.find_children("*","MeshInstance3D",true,false):
		if visual==compact:continue
		for surface in visual.mesh.get_surface_count():
			var mat: Material=visual.get_active_material(surface)
			if mat is StandardMaterial3D and mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
				check(visual.visible,label+" transparent/mixed visual remains independently visible")
		if visual.visible:continue
		original.append(visual)
		surface_count+=visual.mesh.get_surface_count()
	check(surface_count==expected_before and compact.mesh.get_surface_count()==expected_after,label+" expected material surface reduction")
	check_geometry(model,original,compact,label)
	print(label,": ",surface_count," -> ",compact.mesh.get_surface_count()," opaque surfaces")
	return compact

func _initialize() -> void:call_deferred("verify")
func verify() -> void:
	var room=load("res://scripts/room_kit.gd").new();root.add_child(room)
	var originals: Array=[]
	for i in range(3):
		var mesh=room.box(Vector3(i*3,1,0),Vector3(1+i*.3,2,.4),room.dark,true)
		mesh.rotation.y=i*.15;originals.append(mesh)
	room.batch_static_boxes()
	var batch=room.get_node("StaticBoxBatch")
	if batch.multimesh.instance_count!=3:push_error("All three boxes must be instanced");quit(1);return
	for i in range(3):
		var original=originals[i]
		# The dummy headless renderer does not retain readable GPU transforms.
		# Verify physical behavior here; real WebGL screenshots verify rendering.
		if original.visible:push_error("Original must not render over its instance");quit(1);return
	await physics_frame;await physics_frame
	for i in range(3):
		var ray=PhysicsRayQueryParameters3D.create(Vector3(i*3,1,3),Vector3(i*3,1,-3),17)
		if room.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			push_error("Batching must retain solid and vision collisions");quit(1);return
	var keyboard: Node3D=room.desktop_prop("keyboard-detailed",Vector3(0,.8,0),.44)
	var rotated: Node3D=room.desktop_prop("keyboard-detailed",Vector3(2,.8,0),.44)
	rotated.rotation.y=PI/2
	var compact:=inspect_compaction(keyboard,67,4,"Keyboard")
	var second:=rotated.get_node_or_null(NodePath(str(rotated.get_child(0).name)+"/CompactOpaqueVisual")) as MeshInstance3D
	check(compact!=null and second!=null and compact.mesh==second.mesh,"Repeated keyboards share one compact resource")
	check(keyboard.get_meta("prop_size").is_equal_approx(rotated.get_meta("prop_size")) and keyboard.position.y==rotated.position.y,"Original prop pivot/normalized size preserved")
	inspect_compaction(room.imported("res://assets/props/chemistry_set/chemistry_set_1k.gltf",Vector3(4,.8,0),.85),13,1,"Chemistry set")
	inspect_compaction(room.imported("res://assets/props/reviewed/vintage_microscope/vintage_microscope_1k.gltf",Vector3(6,.8,0),0,.48),7,1,"Vintage microscope")
	# The eleven authored Metro desks are nine opaque pieces of one material.
	# Verify the exact mesh on the fitted 80cm worktop and test a rotated copy's
	# existing bottom-centred collision separately from the new render mesh.
	var desk_path:="res://assets/props/metal_office_desk/metal_office_desk_1k.gltf"
	var desk_a: Node3D=room.imported(desk_path,Vector3(8,0,0),1.8)
	var desk_b: Node3D=room.imported(desk_path,Vector3(11,0,0),1.8)
	desk_b.rotation.y=PI/2
	for desk in [desk_a,desk_b]:
		var size: Vector3=desk.get_meta("prop_size")
		desk.scale.y=.8/size.y
		room.prop_collision(desk)
		var solid: StaticBody3D=desk.get_meta("collision_body")
		var shape: BoxShape3D=solid.get_child(0).shape
		check(shape.size.is_equal_approx(size*desk.scale.abs()) and solid.position.is_equal_approx(desk.position+Vector3(0,.4,0)) and is_equal_approx(solid.rotation.y,desk.rotation.y),"Desk fitted collision metadata and placement stay unchanged")
	var compact_desk:=inspect_compaction(desk_a,9,1,"Metal office desk")
	var second_desk:=desk_b.get_child(0).get_node_or_null("CompactOpaqueVisual") as MeshInstance3D
	check(compact_desk!=null and second_desk!=null and compact_desk.mesh==second_desk.mesh,"Repeated desks share a compact mesh")
	room.batch_static_props()
	var batches:=get_nodes_in_group("static_prop_batch")
	check(batches.size()==5,"Repeated keyboards and desks render in five batches rather than seventy-six")
	for node in batches:
		check(node.multimesh.instance_count==2,"Each compact material surface instances both placements")
	if compact!=null and second!=null:check(not compact.visible and not second.visible,"Compact source visuals do not render over their instances")
	if compact_desk!=null and second_desk!=null:check(not compact_desk.visible and not second_desk.visible,"Compact desk visuals render only via the batch")
	await physics_frame;await physics_frame
	for desk in [desk_a,desk_b]:
		var ray:=PhysicsRayQueryParameters3D.create(desk.position+Vector3(0,.4,2),desk.position+Vector3(0,.4,-2),17)
		var hit: Dictionary=room.get_world_3d().direct_space_state.intersect_ray(ray)
		check(hit.get("collider")==desk.get_meta("collision_body"),"Fitted desk still blocks movement and vision at authored location")
	print("STATIC BOX / PROP BATCH CHECKS: ", "PASS" if failures==0 else "FAIL"," / ",failures," failures")
	quit(0 if failures==0 else 1)
