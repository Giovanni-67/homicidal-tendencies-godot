extends SceneTree
class EyeListener extends Node3D:
	var eye_height := 1.62
	func view_origin() -> Vector3:
		return to_global(Vector3.UP*eye_height)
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
	# Silent conversation poses must not fake ongoing speech. Looking at a
	# crouched/standing listener should follow their height and settle gently.
	var speaker = load("res://scripts/cast.gd").new()
	root.add_child(speaker)
	speaker.setup_identity("dexter")
	speaker.set_activity("Talk")
	for frame in range(12):speaker._process(.05)
	assert(speaker.speech_blend<.01,"A silent listener does not continuously gesture as though speaking")
	speaker.set_meta("routine_controlled",true)
	listener.global_position=speaker.to_global(Vector3(1,3,1))
	speaker.set_speaking(true,listener)
	speaker.sample_pose(.5)
	assert(speaker.gaze_pitch<-.10 and speaker.speaking_turn>0.0 and speaker.speaking_turn<=.32,"Body-controlled speakers follow the listener with a restrained residual head turn")
	assert(not speaker.original_rotations.has(speaker.bone_ids.Spine2),"Residual head turn should not twist the torso a second time")
	listener.global_position=speaker.to_global(Vector3(1,.4,1))
	speaker.sample_pose(.5)
	assert(speaker.gaze_pitch>.10,"Lower listener produces a downward head angle")
	var player:=EyeListener.new()
	root.add_child(player)
	player.global_position=speaker.to_global(Vector3(0,0,2))
	speaker.set_speaking(true,player)
	speaker.sample_pose(1.0)
	assert(absf(speaker.gaze_pitch)<.13,"Look at the standing player viewpoint, not their feet")
	player.eye_height=1.02
	speaker.sample_pose(1.0)
	assert(speaker.gaze_pitch>.12,"Follow a lowered player viewpoint rather than the body origin")
	speaker.set_speaking(true,listener)
	player.free()
	# Gesture intervals intentionally include periods without hand motion.
	speaker.pose_clock=speaker.speech_started_at+.4
	speaker.sample_pose(.1)
	assert(speaker.original_rotations.has(speaker.bone_ids.RightForeArm),"Emphasized speech animates a nearby arm")
	speaker.pose_clock=speaker.speech_started_at+1.4
	speaker.sample_pose(.1)
	assert(not speaker.original_rotations.has(speaker.bone_ids.RightForeArm),"Gesture pauses restore the authored forearm pose")
	speaker.set_motion(true)
	speaker.pose_clock=speaker.speech_started_at+.4
	speaker.sample_pose(.1)
	assert(not speaker.original_rotations.has(speaker.bone_ids.RightForeArm),"Conversation offsets never replace walking arm swing")
	speaker.set_motion(false)
	speaker.set_speaking(false)
	for frame in range(26):speaker._process(.05)
	assert(absf(speaker.gaze_pitch)<.001,"Returning to idle clears eye-line pitch")
	speaker.free()
	# Validate the physical reference, not just proximity to the character.
	var reader=load("res://scripts/cast.gd").new()
	root.add_child(reader)
	reader.setup_identity("debra")
	reader.seat_for_review()
	reader.set_speaking(true,listener)
	var page: Mesh=reader.review_paper.mesh
	assert(page==cast.get_review_form_mesh() and page.get_surface_count()==1,"One shared draw surface for every reviewer")
	var arrays: Array=page.surface_get_arrays(0)
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	assert(vertices.size()==48 and page.get_aabb().size.y<.005,"Use a thin bent sheet, not a solid block")
	assert(uvs[0].distance_to(uvs[1])>.1 and uvs[24].distance_to(uvs[25])<.001,"Printed front; blank reverse")
	for i in range(8):
		reader._process(.06)
		var left: Vector3=reader.to_local(reader.skeleton.to_global(reader.skeleton.get_bone_global_pose(reader.bone_ids.LeftHand).origin))
		var right: Vector3=reader.to_local(reader.skeleton.to_global(reader.skeleton.get_bone_global_pose(reader.bone_ids.RightHand).origin))
		var held: Transform3D=reader.review_paper.transform
		assert(absf(held.basis.x.dot((left-right).normalized()))>.999,"Page width must follow both wrists in a turning pose")
		assert(held.origin.distance_to((left+right)*.5)<.05 and held.basis.y.y>0,"Paper stays near grip with printed face up")
	assert(reader.original_rotations.has(reader.bone_ids.Head) and reader.original_rotations.has(reader.bone_ids.Neck),"Review focus should engage neck and head rather than faking eye motion")
	reader.set_speaking(false)
	reader.set_attention_target(listener)
	var page_before: Mesh=reader.review_paper.mesh
	reader.sample_pose(.5)
	assert(not reader.speaking and reader.attention_blend>.8 and reader.review_paper.mesh==page_before and reader.review_paper.visible,"Silent attention focuses a reader without starting speech or losing the page")
	var from_head: Vector3=reader.skeleton.to_global(reader.skeleton.get_bone_global_pose(reader.bone_ids.Head).origin)
	assert(reader.view_origin().distance_to(from_head)<.1,"Coworkers follow the posed head, not the actor base")
	reader.set_attention_target()
	for frame in range(25):reader._process(.05)
	assert(reader.attention_blend<.01 and reader.review_paper.visible,"Returning attention to page releases the silent gaze without hiding paper")
	reader.set_activity("Idle")
	assert(not reader.review_paper.visible,"Put paper away when leaving review")
	reader.free()
	listener.free()
	quit(0 if success else 1)
