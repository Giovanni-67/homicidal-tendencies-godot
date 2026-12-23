extends SceneTree
func _initialize() -> void:
	call_deferred("verify")
func verify() -> void:
	var cast = load("res://scripts/cast.gd").new()
	root.add_child(cast)
	cast.position = Vector3(8,0,-4)
	cast.setup("res://assets/characters/Player.glb")
	await process_frame
	var idle_start: float = cast.animation.current_animation_position
	for i in range(15):cast._process(.02)
	assert(cast.animation.current_animation_position>idle_start,"Staggered idle must advance")
	cast.set_motion(true)
	cast.animation.advance(0)
	var walk_start: float = cast.animation.current_animation_position
	cast._process(.02)
	assert(cast.animation.current_animation_position>walk_start,"Walking must advance every frame")
	cast.set_motion(false)
	var low := INF
	var high := -INF
	for m in cast.find_children("*","MeshInstance3D",true,false):
		var skeleton: Skeleton3D = m.get_node(m.skeleton)
		for surface in range(m.mesh.get_surface_count()):
			var arrays: Array = m.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var influences := bones.size()/vertices.size()
			for index in range(vertices.size()):
				var vertex := Vector3.ZERO
				for joint in range(influences):
					var offset := index*influences+joint
					if weights[offset] > 0:
						var bind: int = bones[offset]
						var bone_index: int = m.skin.get_bind_bone(bind)
						bone_index = skeleton.find_bone(m.skin.get_bind_name(bind)) if bone_index < 0 else bone_index
						if bone_index < 0:
							push_error("Invalid skeleton binding")
							quit(1)
							return
						vertex += (skeleton.get_bone_global_pose(bone_index) * m.skin.get_bind_pose(bind) * vertices[index]) * weights[offset]
				vertex = skeleton.global_transform * vertex
				low = minf(low,vertex.y)
				high = maxf(high,vertex.y)
	print("ACTUAL SKIN HEIGHT ",high-low," FEET ",low)
	var success := high-low > 1.5 and high-low < 2.05 and absf(low) < 0.2
	if not success: push_error("Imported skin must remain human-sized and grounded at translated owner")
	var listener := Node3D.new()
	root.add_child(listener)
	listener.global_position=cast.to_global(Vector3(2,1,4))
	cast.set_speaking(true,listener)
	cast.pose_elapsed=0.0
	cast._process(.05)
	assert(cast.speech_blend>0.0 and cast.speech_blend<.7,"Speech should ease in at its first active sample")
	assert(cast.speaking_turn>0.0,"A fixed speaker turns towards the listener")
	# Exponential easing must be independent of the idle/active sample frequency.
	cast.speech_blend=0.0
	cast.speaking_turn=0.0
	cast.sample_pose(.1)
	var whole_turn: float=cast.speaking_turn
	var whole_blend: float=cast.speech_blend
	cast.speech_blend=0.0
	cast.speaking_turn=0.0
	cast.sample_pose(.05)
	cast.sample_pose(.05)
	assert(is_equal_approx(cast.speaking_turn,whole_turn) and is_equal_approx(cast.speech_blend,whole_blend),"Pose timing must not depend on sample cadence")
	cast.set_speaking(false)
	cast._process(.05)
	assert(cast.speech_blend>0.0 and cast.speech_blend<whole_blend,"Speech should ease out instead of snapping")
	for frame in range(20):cast._process(.05)
	assert(cast.speech_blend<.01 and absf(cast.speaking_turn)<.01,"Ended speech returns to an idle pose")
	listener.free()
	quit(0 if success else 1)
