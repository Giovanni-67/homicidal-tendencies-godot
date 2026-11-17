extends Node3D
var animation: AnimationPlayer
var moving := false
var root_model: Node3D
var idle_elapsed := 0.0
func _process(delta: float) -> void:
	if animation==null:return
	if moving:
		animation.advance(delta)
		return
	idle_elapsed+=delta
	if idle_elapsed>=.1:
		animation.advance(idle_elapsed)
		idle_elapsed=0
static func profile(id: String) -> Dictionary:
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/cast.json"))
	for item in roster:
		if item.id == id: return item
	assert(false,"Unknown Miami Metro cast identity: "+id)
	return {}
func setup_identity(id: String) -> void:
	var record := profile(id)
	set_meta("cast_id",id)
	setup(record.model,record.height)
func setup(path: String, height: float = 1.78) -> void:
	root_model = load(path).instantiate()
	add_child(root_model)
	var bounds := AABB()
	var first := true
	for node in root_model.find_children("*", "MeshInstance3D", true, false):
		var relative: Transform3D = global_transform.affine_inverse() * node.global_transform
		var box: AABB = skin_bounds(node) if node.skin != null else relative * node.get_aabb()
		if first: bounds = box; first = false
		else: bounds = bounds.merge(box)
	if not first and bounds.size.y > 0.001:
		var factor := height / bounds.size.y
		root_model.scale *= factor
		root_model.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	var players := root_model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty(): animation = players[0]
	if animation!=null:
		animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		idle_elapsed=-float(get_instance_id()%7)*(.1/7)
	set_motion(false)
func set_motion(walking: bool) -> void:
	moving=walking
	if animation == null: return
	var wanted := "walk" if walking else "idle"
	for name in animation.get_animation_list():
		if wanted in name.to_lower():
			animation.get_animation(name).loop_mode = Animation.LOOP_LINEAR
			if animation.current_animation != name: animation.play(name, 0.2)
			return

func skin_bounds(mesh: MeshInstance3D) -> AABB:
	# Skinned rendering uses skeleton-space transforms; multiplying the visual
	# AABB by the mesh's 0.01 armature scale again produces a 100x size error.
	var skeleton: Skeleton3D = mesh.get_node(mesh.skeleton)
	var first := true
	var result := AABB()
	var relative: Transform3D = global_transform.affine_inverse() * skeleton.global_transform
	for surface in range(mesh.mesh.get_surface_count()):
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var influences := bones.size()/vertices.size()
		for index in range(vertices.size()):
			var vertex := Vector3.ZERO
			for joint in range(influences):
				var offset := index*influences+joint
				if weights[offset] <= 0: continue
				var bind: int = bones[offset]
				var bone: int = mesh.skin.get_bind_bone(bind)
				if bone < 0: bone = skeleton.find_bone(mesh.skin.get_bind_name(bind))
				vertex += (skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind) * vertices[index]) * weights[offset]
			vertex = relative * vertex
			if first: result = AABB(vertex,Vector3.ZERO); first = false
			else: result = result.expand(vertex)
	return result
