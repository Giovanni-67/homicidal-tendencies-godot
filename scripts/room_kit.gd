extends Node3D
const Surfaces=preload("res://scripts/surface_palette.gd")
var cream := material(Color("c6c9bb"))
var teal := material(Color("788d8b"))
var dark := material(Color("303b3b"))
var wood := Surfaces.surface("oak",Color("cbb693"))
var paper := material(Color("e2decb"))
var screen := material(Color("244d53"), true)
var actors: Array = []
# Per-room finishes retain the imported textures, without altering cached GLTF
# resources or creating a new material for every repeated chair/stool.
var seating_finishes: Dictionary = {}
var stool_finish: StandardMaterial3D
var workstation_display_material: StandardMaterial3D
var workstation_display_mesh: QuadMesh
var lab_strip_housing: StandardMaterial3D
var lab_strip_diffuser: StandardMaterial3D
# A compact, source-local mesh can be reused by every copy of a static prop.
# Original assets remain on disk and their scene nodes/pivots are unchanged.
var compact_prop_meshes: Dictionary={}
# Optional room decoration is visual-only. Saved positions, original props and
# collision/interaction nodes stay alive while mutually exclusive batches swap.
var high_detail_active := false
var room_high_batches: Array[MultiMeshInstance3D]=[]
var room_high_hidden: Array[Node3D]=[]
func batch_static_boxes() -> void:
	# Only direct, stationary opaque boxes. Keep their original nodes/colliders
	# for interactions and physics; moving doors, imported art and glass stay separate.
	var groups := {}
	for node in get_children():
		if not node is MeshInstance3D or not node.visible or not node.mesh is BoxMesh:continue
		var mat=node.material_override
		if not mat is StandardMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
		var key := str([mat.albedo_color,mat.roughness,mat.emission_enabled,mat.emission,mat.emission_energy_multiplier,mat.albedo_texture,mat.uv1_scale,node.cast_shadow,node.layers])
		if not groups.has(key):groups[key]=[]
		groups[key].append(node)
	for nodes in groups.values():
		if nodes.size()<3:continue
		var batch := MultiMeshInstance3D.new()
		batch.name="StaticBoxBatch"
		var instances := MultiMesh.new()
		instances.transform_format=MultiMesh.TRANSFORM_3D
		instances.mesh=BoxMesh.new()
		instances.mesh.size=Vector3.ONE
		instances.instance_count=nodes.size()
		batch.multimesh=instances
		batch.material_override=nodes[0].material_override
		batch.cast_shadow=nodes[0].cast_shadow;batch.layers=nodes[0].layers
		add_child(batch)
		for i in range(nodes.size()):
			var transform: Transform3D=nodes[i].transform
			transform.basis=transform.basis*Basis.from_scale(nodes[i].mesh.size)
			instances.set_instance_transform(i,transform)
			nodes[i].visible=false
func wall_finish() -> StandardMaterial3D:
	var m := material(Color("bdc2b8"))
	m.albedo_texture = load("res://assets/materials/PaintedPlaster017_1K-JPG_Color.jpg")
	m.uv1_scale = Vector3(3,2,1)
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3.ONE*1.5
	return m

func batch_static_props() -> void:
	# Only imported, stationary furniture roots. Cast rigs, moving doors and signs
	# are excluded. Original nodes/collision bodies stay in place for interactions.
	var groups: Dictionary={}
	for prop in get_children():
		if prop.get_meta("prop_source","").is_empty():continue
		for visual in prop.find_children("*","MeshInstance3D",true,false):
			if not visual.visible or visual.skin!=null:continue
			var materials: Array=[];var opaque:=true
			for surface in range(visual.mesh.get_surface_count()):
				var mat: Material=visual.get_active_material(surface)
				if not mat is StandardMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:opaque=false;break
				materials.append(mat.get_rid())
			if not opaque:continue
			var source: String=prop.get_meta("prop_source")
			# Keep each model ID separable when an optional room pack replaces it.
			# Repeated identical props still share one batch per existing material.
			visual.set_meta("static_prop_source",source)
			var key:=str([source,visual.mesh.get_rid(),materials,visual.cast_shadow,visual.layers])
			if not groups.has(key):groups[key]=[]
			groups[key].append(visual)
	for visuals in groups.values():
		if visuals.size()<2:continue
		var first: MeshInstance3D=visuals[0]
		for surface in range(first.mesh.get_surface_count()):
			var mesh:=ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,first.mesh.surface_get_arrays(surface))
			var instances:=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_3D
			instances.mesh=mesh;instances.instance_count=visuals.size()
			var batch:=MultiMeshInstance3D.new();batch.name="StaticPropBatch"
			batch.multimesh=instances;batch.material_override=first.get_active_material(surface)
			batch.cast_shadow=first.cast_shadow;batch.layers=first.layers
			batch.set_meta("static_prop_source",first.get_meta("static_prop_source"))
			batch.add_to_group("static_prop_batch");add_child(batch)
			for i in range(visuals.size()):instances.set_instance_transform(i,global_transform.affine_inverse()*visuals[i].global_transform)
		for visual in visuals:visual.visible=false
# Room-specific wrappers provide their fixed registry IDs. A status/payload
# failure never partially hides the original Low scene.
func set_room_high_detail(enabled: bool, pack: Node, ids: Array) -> bool:
	if enabled==high_detail_active:return true
	if not enabled:
		for batch in room_high_batches:
			if is_instance_valid(batch):batch.free()
		for visual in room_high_hidden:
			if is_instance_valid(visual):visual.visible=true
		room_high_batches.clear()
		room_high_hidden.clear()
		high_detail_active=false
		return true
	if not is_instance_valid(pack) or not pack.has_method("make_scene"):return false
	var placements: Dictionary={}
	var hide: Array[Node3D]=[]
	for node in get_children():
		if node is MultiMeshInstance3D and node.visible:
			var source: String=node.get_meta("static_prop_source","")
			if source.get_file().get_basename() in ids:hide.append(node)
		if not node is Node3D:continue
		var source: String=node.get_meta("prop_source","")
		var id:=source.get_file().get_basename()
		if not id in ids:continue
		if not placements.has(id):placements[id]=[]
		placements[id].append(node)
		# A visible leaf that did not get batched is replaced; a hidden leaf
		# stays hidden again on return to Low, not duplicated over the batch.
		for visual in node.find_children("*","MeshInstance3D",true,false):
			if visual.visible:hide.append(visual)
	var pending: Array[MultiMeshInstance3D]=[]
	for id in ids:
		var source: Node3D=pack.make_scene(id)
		if not is_instance_valid(source) or not placements.has(id):
			if is_instance_valid(source):source.free()
			for batch in pending:batch.free()
			return false
		var replacement:=room_detail_batches(id,source,placements[id])
		if replacement.is_empty():
			for batch in pending:batch.free()
			return false
		pending.append_array(replacement)
	for visual in hide:visual.visible=false
	for batch in pending:add_child(batch)
	room_high_hidden=hide
	room_high_batches=pending
	high_detail_active=true
	return true

func room_detail_batches(id: String, source: Node3D, placements: Array) -> Array[MultiMeshInstance3D]:
	# Keep the old fitted envelope (including rotated and vertically rescaled
	# shelves), independent of each optional asset's original source origin.
	source.visible=false
	add_child(source)
	var meshes:=source.find_children("*","MeshInstance3D",true,false)
	if source is MeshInstance3D:meshes.push_front(source)
	var bounds:=AABB()
	var first:=true
	var triangles:=0
	var surfaces:=0
	for visual: MeshInstance3D in meshes:
		if visual.mesh==null:continue
		var local: Transform3D=source.global_transform.affine_inverse()*visual.global_transform
		var a: AABB=local*visual.get_aabb()
		bounds=a if first else bounds.merge(a)
		first=false
		for index in visual.mesh.get_surface_count():
			var arrays: Array=visual.mesh.surface_get_arrays(index)
			var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			triangles+=int((indices.size() if not indices.is_empty() else vertices.size())/3.0)
			surfaces+=1
	# The source registry is prepared offline; runtime also has a finite
	# per-model geometry/material budget and rejects malformed empty bounds.
	if first or bounds.size.x<.0001 or bounds.size.y<.0001 or bounds.size.z<.0001 or triangles<1 or triangles>12000 or surfaces>12:
		source.free()
		return []
	var result: Array[MultiMeshInstance3D]=[]
	for visual: MeshInstance3D in meshes:
		if visual.mesh==null:continue
		var relative:=source.global_transform.affine_inverse()*visual.global_transform
		for surface in visual.mesh.get_surface_count():
			var selected:=ArrayMesh.new()
			selected.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,visual.mesh.surface_get_arrays(surface))
			var multi:=MultiMesh.new()
			multi.transform_format=MultiMesh.TRANSFORM_3D
			multi.mesh=selected
			multi.instance_count=placements.size()
			var batch:=MultiMeshInstance3D.new()
			batch.name="HighRoom_"+id
			batch.multimesh=multi
			batch.material_override=visual.get_active_material(surface)
			batch.set_meta("room_high_id",id)
			if placements[0].get_meta("room_high_shadow_off",false):
				batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in placements.size():
				var placement: Node3D=placements[i]
				var target_size: Vector3=placement.get_meta("prop_size")
				var fit: Vector3=target_size/bounds.size
				var center:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
				var normalize:=Transform3D(Basis.from_scale(fit),-center*fit)
				multi.set_instance_transform(i,global_transform.affine_inverse()*placement.global_transform*normalize*relative)
			result.append(batch)
	source.free()
	return result

func material(color: Color, emission: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if emission:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.5
	return m
func box(pos: Vector3, size: Vector3, mat: Material, solid: bool = false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.material_override = mat
	mesh.position = pos
	add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = 17 # movement (1) and opaque vision cover (16)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		mesh.add_child(body)
	return mesh

func prop_collision(prop: Node3D) -> void:
	# One bottom-centered box per large prop, matching its final scaled bounds.
	var size: Vector3 = prop.get_meta("prop_size") * prop.scale.abs()
	var body := StaticBody3D.new()
	body.name = "FurnitureSolid"
	body.collision_layer = 17
	add_child(body)
	body.position = prop.position + Vector3(0,size.y/2,0)
	body.rotation.y = prop.rotation.y
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	prop.set_meta("collision_body",body)

func interior(id: String, pos: Vector3, width: float, yaw: float=0.0, height: float=0.0) -> Node3D:
	# Keep the reviewed model's UVs, normal maps and roughness; no generic override.
	var resolution: String="2k" if id in ["sofa_02","modern_arm_chair_01","modern_coffee_table_01","modern_wooden_cabinet"] else "1k"
	var prop:=imported("res://assets/props/interiors/"+id+"/"+id+"_"+resolution+".gltf",pos,width,height)
	prop.name=id;prop.rotation.y=yaw;prop.add_to_group("reviewed_interior")
	return prop

func door_detail(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, id: String) -> MeshInstance3D:
	var visual:=MeshInstance3D.new();visual.name=id
	var mesh:=BoxMesh.new();mesh.size=size;visual.mesh=mesh
	visual.material_override=mat;visual.position=pos;parent.add_child(visual,true)
	return visual

func door_hardware(leaf: Node3D, width: float) -> void:
	var metal:=material(Color("9daba8"));metal.metallic=.75;metal.roughness=.28
	for z in [-.055,.055]:
		door_detail(leaf,Vector3(width*.38,-.15,z),Vector3(.055,.22,.018),metal,"HandlePlate")
		door_detail(leaf,Vector3(width*.33,-.1,z*1.8),Vector3(.17,.035,.035),metal,"LeverHandle")
	# Knuckles sit on the real hinge axis, rather than on the latch-side jamb.
	for y in [-.95,0,.95]:
		var hinge:=MeshInstance3D.new();hinge.name="HingeKnuckle"
		var mesh:=CylinderMesh.new();mesh.top_radius=.025;mesh.bottom_radius=.025;mesh.height=.13
		hinge.mesh=mesh;hinge.material_override=metal;hinge.position=Vector3(-width/2-.015,y,.02)
		leaf.add_child(hinge,true)

func wall_clock(pos: Vector3, yaw: float=0) -> void:
	var face:=cylinder(pos,.23,.035,paper);face.name="OfficeWallClock";face.rotation=Vector3(PI/2,yaw,0)
	var holder:=Node3D.new();holder.position=pos;holder.rotation.y=yaw;add_child(holder)
	for i in range(12):
		var angle:=i*TAU/12
		var tick:=door_detail(holder,Vector3(sin(angle)*.19,cos(angle)*.19,.023),Vector3(.012,.035,.008),dark,"ClockTick")
		tick.rotation.z=-angle
	var minute:=door_detail(holder,Vector3(.045,.055,.03),Vector3(.014,.15,.008),dark,"MinuteHand");minute.rotation.z=-.65
	door_detail(holder,Vector3(-.045,.0,.04),Vector3(.12,.018,.008),dark,"HourHand")
func sign_text(text: String, pos: Vector3, size: int = 40, yaw: float = 0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = size
	label.pixel_size = 0.006
	label.modulate = Color("eceddc")
	label.outline_size = 0
	label.shaded = true
	label.rotation.y = yaw
	add_child(label)
	return label
func interact(id: String, label: String, pos: Vector3, size: Vector3, solid: bool = false) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 3 if solid else 2
	body.set_meta("interaction", id)
	body.set_meta("label", label)
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	shape.shape = cube
	body.add_child(shape)
	add_child(body)
func imported(path: String, pos: Vector3, desired_width: float, desired_height: float = 0.0) -> Node3D:
	# A placement root gives every static prop a bottom-centered pivot, so turning
	# a chair or lamp cannot rotate it around an arbitrary source-file origin.
	var placement := Node3D.new()
	add_child(placement)
	var model: Node3D = load(path).instantiate()
	placement.add_child(model)
	var bounds := AABB()
	var first := true
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (model.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		if first: bounds = a; first = false
		else: bounds = bounds.merge(a)
	# Only these reviewed stationary props have many distinct opaque meshes
	# with shared materials. Keep all transparent/mixed visuals independent
	# so per-object glass ordering cannot change.
	if path.ends_with("/keyboard-detailed.glb") or path.ends_with("/metal_office_desk_1k.gltf") or path.ends_with("/chemistry_set_1k.gltf") or path.ends_with("/vintage_microscope_1k.gltf"):
		compact_opaque_model(model,path)
	if bounds.size.x > 0.001:
		var factor := desired_height / bounds.size.y if desired_height > 0.0 else desired_width / bounds.size.x
		model.scale *= factor
		model.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
		placement.set_meta("prop_size",bounds.size*factor)
	placement.position = pos
	placement.set_meta("prop_source",path)
	if path.ends_with("/metal_stool_01_1k.gltf"):
		for visual in model.find_children("*","MeshInstance3D",true,false):
			for surface in range(visual.mesh.get_surface_count()):
				var original=visual.get_active_material(surface)
				if not original is StandardMaterial3D:continue
				if stool_finish==null:
					stool_finish=original.duplicate()
					# Keep the worn metal/wood maps but avoid crushed, mirror-dark legs
					# in the low-intensity Compatibility renderer's interior reflections.
					stool_finish.metallic=.38
					stool_finish.roughness=.82
				visual.set_surface_override_material(surface,stool_finish)
	return placement

func compact_opaque_model(model: Node3D, key: String) -> void:
	# Bake identical opaque surfaces into the model's original local space;
	# imported() still computes placement bounds from the full original asset.
	# Do not touch skin, transparency, multi-material glass objects, or nodes
	# carrying a nonstandard render layer/shadow treatment.
	if not compact_prop_meshes.has(key):
		var groups: Dictionary={}
		var paths: Array[NodePath]=[]
		var original_surface_count := 0
		for visual in model.find_children("*","MeshInstance3D",true,false):
			if not visual.is_visible_in_tree() or visual.skin!=null or not visual.mesh is ArrayMesh:continue
			if visual.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON or visual.layers!=1 or visual.mesh.get_blend_shape_count()>0:continue
			var transform: Transform3D=model.global_transform.affine_inverse()*visual.global_transform
			# Reviewed models use rigid transforms. Decline unsupported scales
			# or reflections rather than risk changing normal/tangent behavior.
			if not transform.basis.is_equal_approx(transform.basis.orthonormalized()) or transform.basis.determinant()<=0.0:continue
			var opaque:=true
			for surface in visual.mesh.get_surface_count():
				var mat: Material=visual.get_active_material(surface)
				if not mat is StandardMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or visual.mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES:
					opaque=false;break
			if not opaque:continue
			paths.append(model.get_path_to(visual))
			for surface in visual.mesh.get_surface_count():
				var mat: Material=visual.get_active_material(surface)
				# Importer compression flags aren't vertex attributes; append_from
				# decodes the arrays. Group the standard attribute-presence bits.
				var attributes: int=visual.mesh.surface_get_format(surface)&((1<<Mesh.ARRAY_MAX)-1)
				var group_key:=str([mat.get_rid(),attributes])
				if not groups.has(group_key):
					var tool:=SurfaceTool.new()
					tool.begin(Mesh.PRIMITIVE_TRIANGLES)
					groups[group_key]={"builder":tool,"material":mat}
				groups[group_key].builder.append_from(visual.mesh,surface,transform)
				original_surface_count+=1
		if original_surface_count<=groups.size():return
		var merged:=ArrayMesh.new()
		for group in groups.values():
			var tool: SurfaceTool=group.builder
			tool.set_material(group.material)
			tool.commit(merged)
		if merged.get_surface_count()!=groups.size():return
		compact_prop_meshes[key]={"mesh":merged,"paths":paths,"original_surfaces":original_surface_count}
	var cached: Dictionary=compact_prop_meshes[key]
	# Leave every authored node/transform in its original scene for bounds,
	# interaction metadata and collision grounding; only stop its rendering.
	for path in cached.paths:
		if not model.has_node(path):return
	var compact:=MeshInstance3D.new()
	compact.name="CompactOpaqueVisual"
	compact.mesh=cached.mesh
	compact.set_meta("original_surfaces",cached.original_surfaces)
	compact.add_to_group("compact_opaque_prop")
	model.add_child(compact)
	for path in cached.paths:
		model.get_node(path).visible=false

func add_workstation_display(monitor: Node3D, width: float) -> void:
	if workstation_display_material==null:
		# A small, reusable, purely decorative desktop texture. No case data, text,
		# real records, animation, or screen-capture viewport is involved.
		var canvas:=Image.create(256,116,false,Image.FORMAT_RGBA8)
		canvas.fill(Color("394e59"))
		canvas.fill_rect(Rect2i(3,3,250,106),Color("819196"))
		canvas.fill_rect(Rect2i(3,3,250,11),Color("304f61"))
		canvas.fill_rect(Rect2i(9,7,54,3),Color("c3d2d2"))
		for x in [230,237,244]:canvas.fill_rect(Rect2i(x,6,4,4),Color("8ca7b1"))
		canvas.fill_rect(Rect2i(7,18,52,86),Color("546b76"))
		for y in [25,39,53,67,81]:
			canvas.fill_rect(Rect2i(11,y,6,6),Color("a6b4b1"))
			canvas.fill_rect(Rect2i(22,y+1,29,3),Color("91a5aa"))
		canvas.fill_rect(Rect2i(63,18,186,86),Color("abb6b3"))
		canvas.fill_rect(Rect2i(67,22,178,12),Color("627f89"))
		for x in [73,125,183]:canvas.fill_rect(Rect2i(x,26,34,3),Color("bbc9c7"))
		for i in range(6):
			var y:=37+i*10
			if i%2==0:canvas.fill_rect(Rect2i(67,y,178,9),Color("bbc3bd"))
			canvas.fill_rect(Rect2i(73,y+3,31,3),Color("6a8188"))
			canvas.fill_rect(Rect2i(125,y+3,35+(i%3)*5,3),Color("889e9e"))
			canvas.fill_rect(Rect2i(184,y+2,7,5),Color("b4a66e") if i==2 else Color("718e83"))
		canvas.fill_rect(Rect2i(3,108,250,5),Color("375a69"))
		canvas.fill_rect(Rect2i(8,109,36,2),Color("829b9e"))
		canvas.generate_mipmaps()
		workstation_display_material=StandardMaterial3D.new()
		workstation_display_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		workstation_display_material.albedo_texture=ImageTexture.create_from_image(canvas)
		workstation_display_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		workstation_display_mesh=QuadMesh.new()
		workstation_display_mesh.size=Vector2(.92,.405)
	# These ratios fit the reviewed monitor.glb's recessed face, not its bezel.
	# The positive Z offset is above the original screen but behind the bezel rim.
	var display:=MeshInstance3D.new()
	display.name="WorkstationDisplay"
	display.mesh=workstation_display_mesh
	display.material_override=workstation_display_material
	display.scale=Vector3.ONE*width
	display.position=Vector3(0,width*.3845,width*.0016)
	display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	monitor.add_child(display)
func desk(pos: Vector3, owner: String, include_chair: bool = true) -> void:
	var table := imported("res://assets/props/metal_office_desk/metal_office_desk_1k.gltf", pos, 1.8)
	# Fit the real desk to the authored 80cm working height; no floating overlay.
	var size: Vector3 = table.get_meta("prop_size")
	table.scale.y = .8/size.y
	prop_collision(table)
	var monitor := desktop_prop("monitor",pos+Vector3(0,.805,-.22),.64)
	monitor.add_to_group("office_monitor")
	desktop_prop("keyboard-detailed",pos+Vector3(0,.805,.24),.44)
	desktop_prop("mouse",pos+Vector3(.36,.805,.24),.075)
	for i in range(4):
		var file := box(pos + Vector3(-0.63 + i*0.025,.802+i*.003,0.0), Vector3(.35,.003,.3), paper)
		file.rotation.y = i * 0.12
	desktop_prop("office-phone",pos+Vector3(.64,.805,-.15),.26)
	box(pos+Vector3(.53,.845,.38),Vector3(.45,.09,.035),dark)
	var plaque:=sign_text(owner,pos+Vector3(.53,.845,.401),9)
	# Higher raster resolution at the same physical type size keeps desk names
	# crisp without making sign geometry, hit targets or text content bigger.
	plaque.font_size=36
	plaque.pixel_size=.0015
	plaque.shaded=false
	if include_chair:chair(pos+Vector3(0,0,1.0), true)
func actor(id: String, pos: Vector3, yaw: float = 0.0, seated: bool = false) -> void:
	var model = load("res://scripts/cast.gd").new()
	add_child(model)
	model.position = pos
	model.rotation.y = yaw
	model.setup_identity(id)
	if seated:
		model.seat_for_review()
		# Only the already occupied command station gets the review target.
		# Bind the nearby real display center, not a guessed world coordinate.
		if id=="matthews":
			var closest := 1.6
			for monitor in get_tree().get_nodes_in_group("office_monitor"):
				if monitor.get_parent()!=self:continue
				var display := monitor.get_node_or_null("WorkstationDisplay") as Node3D
				if not is_instance_valid(display):continue
				var distance: float=model.global_position.distance_to(display.global_position)
				if distance<closest:
					closest=distance;model.station_review_display=display
	model.add_to_group("miami_metro_cast")
	interact(id, "Talk to "+model.profile(id).name, pos+Vector3(0,.73,.09) if seated else pos+Vector3(0,.95,0), Vector3(.75,1.46,.74) if seated else Vector3(.75,1.9,.65),true)

func cylinder(pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	add_child(node)
	return node
func chair(pos: Vector3, blue: bool = false, yaw: float = PI, occupant: String = "") -> void:
	var seat := imported("res://assets/props/reviewed/office-chair.glb",pos,.65)
	seat.rotation.y = yaw
	# A seated actor and their chair share one interaction solid. A second
	# furniture box would swallow lower interaction rays aimed at the actor.
	if occupant.is_empty(): prop_collision(seat)
	else: seat.set_meta("occupant",occupant)
	for mesh in seat.find_children("*","MeshInstance3D",true,false):
		for surface in range(mesh.mesh.get_surface_count()):
			var original: Material = mesh.get_active_material(surface)
			if not original is StandardMaterial3D:continue
			var label:=original.resource_name
			if label not in ["Chair","Black","Grey"]:continue
			var key:=label+str(blue if label=="Chair" else false)
			if not seating_finishes.has(key):
				var finish: StandardMaterial3D=original.duplicate()
				# Painted polymer, fabric and steel should not share a shiny black
				# metallic surface. Preserve the model's existing mesh and silhouette.
				match label:
					"Chair":
						finish.albedo_color=Color("345a83") if blue else Color("384543")
						finish.metallic=0.0;finish.roughness=.92
					"Black":
						finish.albedo_color=Color("364043")
						finish.metallic=.05;finish.roughness=.78
					"Grey":
						finish.metallic=.35;finish.roughness=.54
				seating_finishes[key]=finish
			mesh.set_surface_override_material(surface,seating_finishes[key])

func desktop_prop(id: String, pos: Vector3, width: float) -> Node3D:
	var prop := imported("res://assets/props/reviewed/"+id+".glb",pos,width)
	prop.name = id.replace("-","_")
	prop.add_to_group("desktop_prop")
	if id=="monitor":add_workstation_display(prop,width)
	return prop

func furnishing(id: String, pos: Vector3, width: float, yaw: float = 0.0) -> Node3D:
	var prop := imported("res://assets/props/furniture/"+id+".glb",pos,width)
	prop.name=id
	prop.rotation.y=yaw
	for mesh in prop.find_children("*","MeshInstance3D",true,false):
		for index in range(mesh.mesh.get_surface_count()):
			var old: Material=mesh.get_active_material(index)
			# Preserve the books' distinct cover/page colors instead of flat enamel.
			if id=="books":continue
			var label: String=old.resource_name.to_lower()
			var mat: Material=Surfaces.surface("oak") if "wood" in label else Surfaces.surface("linen",Color("7e8962")) if label in ["carpet","pillow"] else Surfaces.surface("enamel",Color("c6c6bc"))
			if label=="metaldark":
				mat=material(Color("253239"));mat.roughness=.36;mat.metallic=.2
			mesh.set_surface_override_material(index,mat)
	return prop

# The four source surfaces are distinct leaves and covers, but the original
# pack uses toy-like mint/pink in real interior light. Share a clothbound
# palette across printed matter in these two rooms, before static batching.
func finish_interior_books() -> void:
	var finishes:Dictionary={"carpetdarker":material(Color("763f3c")),"carpetwhite":material(Color("e6dcc3")),"plant":material(Color("385b57")),"metal":material(Color("63707a"))}
	for prop in get_children():
		if not str(prop.get_meta("prop_source","")).ends_with("/books.glb"):continue
		for visual in prop.find_children("*","MeshInstance3D",true,false):
			for index in visual.mesh.get_surface_count():
				var source:Material=visual.mesh.surface_get_material(index)
				var finish:Material=finishes.get(source.resource_name.to_lower())
				if finish!=null:visual.set_surface_override_material(index,finish)

func task_light(pos: Vector3, warm: bool = false) -> void:
	var lamp:=OmniLight3D.new()
	lamp.position=pos
	lamp.light_color=Color("ffce8c") if warm else Color("dbe9ed")
	lamp.light_energy=.32
	lamp.omni_range=2.6
	lamp.shadow_enabled=false
	add_child(lamp)

# The original center belongs to the old block handle. Keep the new shallow
# U-shaped pull around this point so it fits the same cabinet and passage.
func lab_cabinet_pull(pos: Vector3, span: float, normal: Vector3, vertical: bool, mat: Material) -> void:
	var axis:=Vector3.UP if vertical else Vector3.UP.cross(normal)
	var width_axis:=axis.cross(normal).abs()
	var positive_axis:=axis.abs()
	var depth_axis:=normal.abs()
	var grip:=box(pos+normal*.011,positive_axis*span+width_axis*.021+depth_axis*.018,mat)
	grip.add_to_group("lab_pull_grip")
	for side in [-1,1]:
		var screw_mount:=box(pos-normal*.003+axis*(span*.5-.012)*side,positive_axis*.023+width_axis*.027+depth_axis*.037,mat)
		screw_mount.add_to_group("lab_pull_mount")

# A slim, flush under-cabinet strip, not an extra local light or a new power
# system. The warm-white lens complements the existing room fill lights.
func lab_task_strip(pos: Vector3, length: float) -> void:
	if lab_strip_housing==null:
		lab_strip_housing=material(Color("83918c"))
		lab_strip_housing.roughness=.48
		lab_strip_diffuser=material(Color("e5e7d9"))
		lab_strip_diffuser.emission_enabled=true
		lab_strip_diffuser.emission=Color("e8eddb")
		lab_strip_diffuser.emission_energy_multiplier=.19
	var housing:=box(pos,Vector3(.24,.052,length),lab_strip_housing)
	housing.add_to_group("lab_task_strip_housing")
	var lens:=box(pos+Vector3.DOWN*.029,Vector3(.185,.009,length-.12),lab_strip_diffuser)
	lens.add_to_group("lab_task_strip_lens")
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func notice_board(pos: Vector3, texture_name: String, identity: String, size: Vector2, yaw: float = 0) -> Node3D:
	var holder := Node3D.new()
	holder.name = identity.to_pascal_case()
	holder.set_meta("identity",identity)
	add_child(holder)
	holder.position = pos
	holder.rotation.y = yaw
	var frame := MeshInstance3D.new()
	var backing := BoxMesh.new()
	backing.size = Vector3(size.x,size.y,.045)
	frame.mesh = backing
	frame.material_override = wood
	holder.add_child(frame)
	var face := MeshInstance3D.new()
	var paper_face := QuadMesh.new()
	paper_face.size = size-Vector2(.055,.055)
	face.mesh = paper_face
	face.position.z = .024
	var print_material := material(Color.WHITE)
	var filename:=texture_name if texture_name.contains(".") else texture_name+".png"
	print_material.albedo_texture = load("res://assets/props/notices/"+filename)
	face.material_override = print_material
	holder.add_child(face)
	return holder

func room_board(id: String, title: String, lines: String, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var board:=mounted_sign(id,title,lines,pos,Vector2(2.2,1.15),yaw)
	board.add_to_group("purpose_board")
	return board

func mounted_sign(id: String, title: String, lines: String, pos: Vector3, size: Vector2, yaw: float = 0.0) -> Node3D:
	var holder:=Node3D.new();holder.name=id
	holder.position=pos;holder.rotation.y=yaw
	holder.set_meta("title",title);holder.set_meta("content",lines)
	holder.add_to_group("readable_sign");add_child(holder)
	var frame:=MeshInstance3D.new();var mesh:=BoxMesh.new()
	mesh.size=Vector3(size.x,size.y,.045);frame.mesh=mesh
	var face:=material(Color("304951") if lines.is_empty() else Color("d5d3c6"));face.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	frame.material_override=face;holder.add_child(frame)
	var header_height:=minf(.23,maxf(.18,size.y*.30))
	var header_center:=minf(size.y*.3,(size.y-header_height)*.5-.012)
	for heading in [true,false]:
		var text:=title if heading else lines
		if text.is_empty():continue
		var label:=Label3D.new();label.text=text
		label.font_size=56 if heading else 40
		label.pixel_size=.002;label.modulate=Color("e4e6d9") if heading else Color("172e37")
		label.outline_size=0;label.shaded=false
		label.position=Vector3(0,header_center if heading and not lines.is_empty() else -.1 if not heading else 0,.03)
		holder.add_child(label)
	if not lines.is_empty():
		var header:=material(Color("304951"));header.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		var header_pane:=door_detail(holder,Vector3(0,header_center,.025),Vector3(size.x-.06,header_height,.004),header,"SignHeader")
		header_pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder
# Original low-cost fitted ceiling fan. Both hubs remain at the original
# blade height; only the rod length changes with the actual support plane.
func fan_cylinder(parent:Node3D,id:String,y:float,top:float,bottom:float,height:float,finish:Material)->MeshInstance3D:
	var visual:=MeshInstance3D.new();visual.name=id
	var mesh:=CylinderMesh.new();mesh.top_radius=top;mesh.bottom_radius=bottom
	mesh.height=height;mesh.radial_segments=12;mesh.rings=0
	visual.mesh=mesh;visual.material_override=finish;visual.position.y=y
	parent.add_child(visual)
	return visual

func fan(pos:Vector3,support_y:float,id:String)->void:
	var fixture:=Node3D.new();fixture.name=id;fixture.position=Vector3(pos.x,0,pos.z)
	add_child(fixture)
	var finish:=material(Color("9ba5a0"));finish.roughness=.78;finish.metallic=.12
	var motor:=material(Color("5f706e"));motor.roughness=.72;motor.metallic=.15
	var blade_finish:=material(Color("788884"));blade_finish.roughness=.86;blade_finish.metallic=.05
	fan_cylinder(fixture,"Canopy",support_y-.032,.145,.085,.064,finish)
	var motor_top:=2.76
	var rod_end:=support_y-.064
	fan_cylinder(fixture,"Stem",(motor_top+rod_end)*.5,.033,.033,rod_end-motor_top+.010,finish)
	fan_cylinder(fixture,"Motor",2.68,.115,.148,.16,motor)
	var rotor:=Node3D.new();rotor.name="Rotor";rotor.position.y=2.59;fixture.add_child(rotor)
	fan_cylinder(rotor,"Hub",-.015,.18,.15,.09,motor)
	# Slightly pitched/tapered paddle sections, attached at radius .155
	# inside the hub, with all four rotating as a single visible surface.
	var rings:Array=[]
	for spec:Array in [[.155,.084,.023],[.34,.205,.033],[.92,.164,.025]]:
		var z:float=spec[0];var half:float=spec[1]*.5;var thick:float=spec[2]*.5
		var pitch:=.13*half
		rings.append([Vector3(-half,-pitch-thick,z),Vector3(half,pitch-thick,z),Vector3(half,pitch+thick,z),Vector3(-half,-pitch+thick,z)])
	var paddle: ArrayMesh=preload("res://scripts/scenic_geometry.gd").loft(rings)
	var blades:=SurfaceTool.new();blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(4):blades.append_from(paddle,0,Transform3D(Basis(Vector3.UP,float(i)*PI*.5),Vector3.ZERO))
	var visual:=MeshInstance3D.new();visual.name="Blades";visual.mesh=blades.commit()
	visual.material_override=blade_finish;rotor.add_child(visual)
	var tween:=create_tween().set_loops()
	tween.tween_property(rotor,"rotation:y",TAU,3.0).from(0.0)
func glass_partition(pos: Vector3, length: float, along_z: bool = false, blinds: bool = true) -> Node3D:
	var glass := material(Color(.68,.79,.78,.12))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness=.2
	glass.metallic=.08
	var size := Vector3(.045,2.82,length) if along_z else Vector3(length,2.82,.045)
	var pane := box(pos+Vector3(0,1.55,0),size,glass,true)
	# Closed blinds are cover; transparent unblinded glass blocks movement only.
	pane.get_node("Solid").collision_layer = 17 if blinds else 1
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for y in [.18,2.97]:box(pos+Vector3(0,y,0),Vector3(.09,.08,length) if along_z else Vector3(length,.08,.09),dark)
	box(pos+Vector3(0,.075,0),Vector3(.12,.15,length) if along_z else Vector3(length,.15,.12),dark,true)
	box(pos+Vector3(0,3.14,0),Vector3(.12,.32,length) if along_z else Vector3(length,.32,.12),cream,true)
	var count := int(ceil(length/1.5))
	for i in range(count+1):
		var offset := -length/2+length*i/count
		box(pos+Vector3(0,1.65,offset) if along_z else pos+Vector3(offset,1.65,0),Vector3(.07,2.7,.07),dark)
	if blinds:
		# Hang the assembly inside the office rather than through the glazing.
		var across:=Vector3.BACK if along_z else Vector3.RIGHT
		var inside:=Vector3.LEFT if along_z else Vector3.FORWARD
		var center:=pos+inside*.091
		var metal:=material(Color("b1b7ab"))
		metal.metallic=.31;metal.roughness=.47
		var rail_finish:=material(Color("737e78"))
		var span:=length-.12
		for i in range(14):
			var slat:=box(center+Vector3.UP*(1.05+i*.105),Vector3(.096,.014,span) if along_z else Vector3(span,.014,.096),metal)
			if along_z:slat.rotation.z=.42
			else:slat.rotation.x=-.42
			slat.add_to_group("metro_blind_slat")
		for y in [1.005,2.48]:
			var rail:=box(center+Vector3.UP*y,Vector3(.106,.051,span) if along_z else Vector3(span,.051,.106),rail_finish)
			rail.add_to_group("metro_blind_rail")
		# Vertical fabric ladders and headrail hangers are stationary and batched.
		for i in range(count):
			var along:=across*(span*((i+.5)/count-.5))
			var tape_size:=Vector3(.009,1.46,.018) if along_z else Vector3(.018,1.46,.009)
			box(center+along+inside*.04+Vector3.UP*1.74,tape_size,rail_finish)
			var start:=center+along+Vector3.UP*2.50
			var end:=pos+along+inside*.034+Vector3.UP*2.94
			var hanger:=box((start+end)*.5,Vector3(.026,start.distance_to(end),.026),rail_finish)
			hanger.quaternion=Quaternion(Vector3.UP,start.direction_to(end))
	return pane
func lighting(warm: bool = false) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("c0d1d8") if warm else Color("aabdc1")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Neutral sky bounce leaves room for the amber practicals and blue lab enamel.
	e.ambient_light_color = Color("d8e1e5") if warm else Color("d3dfe0")
	e.ambient_light_energy = .31 if warm else .32
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34,175,0)
	sun.light_color = Color("ffdfa9") if warm else Color("e9ece5")
	sun.light_energy = .63 if warm else .46
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 32.0
	add_child(sun)
	# Same four local lights and two local shadow maps as before. The apartment
	# uses light spilling off the shutters, desk and kitchen, not the Metro rig.
	if warm:
		room_fill(Vector3(-4.0,2.15,-6.35),Color("e5eff4"),.42,7.0,true)
		room_fill(Vector3(6.2,2.15,-6.35),Color("e5eff4"),.33,5.8,false)
		room_fill(Vector3(-4.7,1.55,2.9),Color("ffdaad"),.33,5.2,true)
		room_fill(Vector3(7.7,2.45,3.1),Color("fff0d8"),.43,6.0,false)
	else:
		# Match the x/z positions of four visible ceiling panels.
		room_fill(Vector3(-9,2.92,-2),Color("e1f1f3"),.53,7.9,true)
		room_fill(Vector3(-1,2.92,-9),Color("e9ede6"),.43,7.1,false)
		room_fill(Vector3(7,2.92,-2),Color("eef2e7"),.51,8.3,true)
		room_fill(Vector3(-1,2.92,5),Color("f2ecdc"),.48,8.0,false)

func room_fill(pos: Vector3, color: Color, energy: float, reach: float, shadows: bool) -> void:
	var light := OmniLight3D.new()
	light.position=pos;light.light_color=color
	light.light_energy=energy;light.omni_range=reach;light.shadow_enabled=shadows
	add_child(light)
func ceiling(extent: Vector2, center: Vector3 = Vector3.ZERO) -> void:
	var beam := material(Color("829b9e"))
	box(center+Vector3(0,3.3,0),Vector3(extent.x,.12,extent.y),Surfaces.surface("ceiling"),true)
	for x in range(int(-extent.x/2),int(extent.x/2),2):
		box(center+Vector3(x,3.2,0),Vector3(.025,.03,extent.y),material(Color("aeb6b1")))
	for z in range(int(-extent.y/2),int(extent.y/2),2):
		box(center+Vector3(0,3.2,z),Vector3(extent.x,.03,.025),material(Color("aeb6b1")))
	for x in [-8,0,8]:
		var mesh := box(center+Vector3(x,3.05,0),Vector3(.28,.42,extent.y),beam,true)
		mesh.name = "BullpenBeam_"+str(x+8)
	var fixtures:=PackedVector3Array()
	var casing:=material(Color("9ba7a2"))
	for z in [-7,0,7]:
		box(center+Vector3(0,3.05,z),Vector3(extent.x,.42,.25),beam,true)
		for x in [-9,-1,7]:
			# Leave a reveal beside the wide cross beams. Fit the same nine
			# fixtures inside the narrower archive instead of straddling its walls.
			var px:=float(x)-.12
			if px-.95 < -extent.x*.5:px=float(x)+2.12
			var pz:=clampf(z-2.0,-extent.y*.5+.42,extent.y*.5-.42)
			var point:=center+Vector3(px,3.17,pz)
			box(point,Vector3(1.9,.045,.8),casing)
			fixtures.append(point+Vector3.DOWN*.024)
	add_troffer_lenses(fixtures)

func add_troffer_lenses(points: PackedVector3Array) -> void:
	if points.is_empty():return
	# The two lamp bands, reflector folds and recessed cross-baffles replace
	# twelve boxes per fixture with a single down-facing print for every lens.
	var image:=Image.create(192,80,false,Image.FORMAT_RGB8)
	image.fill(Color("657574"))
	for row in range(2):
		var y:=3+row*37
		image.fill_rect(Rect2i(3,y,186,36),Color("85938d"))
		image.fill_rect(Rect2i(4,y+3,184,30),Color("a8b9ae"))
		image.fill_rect(Rect2i(6,y+7,180,22),Color("d0ded0"))
		image.fill_rect(Rect2i(7,y+12,178,11),Color("e4edda"))
		image.fill_rect(Rect2i(9,y+15,174,5),Color("f4f4df"))
		for x in range(18,185,16):
			image.fill_rect(Rect2i(x,y,2,36),Color("93a29a"))
			image.fill_rect(Rect2i(x+2,y,1,36),Color("d3dbca"))
	image.generate_mipmaps()
	var lens:=StandardMaterial3D.new()
	lens.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lens.albedo_texture=ImageTexture.create_from_image(image)
	lens.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var face:=QuadMesh.new();face.size=Vector2(1.85,.75)
	var instances:=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.mesh=face;instances.instance_count=points.size()
	var down:=Basis(Vector3.RIGHT,PI*.5)
	for i in range(points.size()):instances.set_instance_transform(i,Transform3D(down,points[i]))
	var panel:=MultiMeshInstance3D.new()
	panel.name="TrofferLenses";panel.multimesh=instances;panel.material_override=lens
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)
