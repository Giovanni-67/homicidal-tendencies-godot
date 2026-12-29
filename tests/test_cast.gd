extends SceneTree
const CAST_IDS:=["dexter","debra","masuka","doakes","batista","matthews","quinn","rita","lundy","harry"]
class EyeListener extends Node3D:
	var eye_height := 1.62
	func view_origin() -> Vector3:
		return to_global(Vector3.UP*eye_height)

func shape_fixture(shape_name: String) -> MeshInstance3D:
	# A synthetic target tests scheduling and suppression without depending
	# on a newly imported asset. Real-skin coverage is exercised below too.
	var mesh:=ArrayMesh.new()
	mesh.add_blend_shape(shape_name)
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	var base: Array=[]
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.UP])
	var target: Array=[]
	target.resize(Mesh.ARRAY_MAX)
	target[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.DOWN*.01])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,[target])
	var visual:=MeshInstance3D.new()
	visual.mesh=mesh
	return visual

func verify_blink_timing() -> void:
	var actor=load("res://scripts/cast.gd").new()
	root.add_child(actor)
	var model:=Node3D.new()
	actor.add_child(model)
	var blink:=shape_fixture("Blink")
	var unrelated:=shape_fixture("Other")
	model.add_child(unrelated)
	actor.discover_blink(model,42)
	assert(actor.blink_targets.is_empty(),"A model exposing only an unrelated blend shape must never opt in to blinking")
	model.add_child(blink)
	actor.discover_blink(model,42)
	assert(actor.blink_targets.size()==1,"Only an explicit Blink target is animated")
	var prior: float=actor.blink_period
	var varied := false
	for i in range(10):
		var interval: float=actor.blink_interval(42,i)
		assert(interval>=3.0 and interval<=6.0 and is_equal_approx(interval,actor.blink_interval(42,i)),"Deterministic blink intervals stay within 3–6 seconds")
		varied=varied or not is_equal_approx(interval,prior)
	assert(varied and not is_equal_approx(actor.blink_interval(42,0),actor.blink_interval(43,0)),"Identities and cycles have staggered timing")
	assert(actor.BLINK_DURATION>=.16 and actor.BLINK_DURATION<=.22,"Blink closes and reopens briefly")
	assert(actor.blink_envelope(0)==0.0 and actor.blink_envelope(.08)==1.0 and actor.blink_envelope(.195)==0.0,"Blink includes fully open and closed poses")
	actor.blink_phase=-.03
	actor.advance_blink(.108)
	assert(is_equal_approx(blink.get_blend_shape_value(0),1.0) and unrelated.get_blend_shape_value(0)==0.0,"Morph target closes without touching another blend shape")
	actor.advance_blink(.15)
	assert(blink.get_blend_shape_value(0)==0.0 and actor.blink_sequence==1,"Blink reopens and schedules its next interval")
	actor.blink_phase=0.0;actor.advance_blink(.08)
	actor.hide()
	assert(blink.get_blend_shape_value(0)==0.0,"Hiding a closing actor resets its eyelids immediately")
	actor.advance_blink(.1)
	assert(is_equal_approx(actor.blink_phase,-actor.blink_period),"Hidden actor does not advance its blink clock")
	actor.show()
	actor.blink_phase=0.0;actor.advance_blink(.08)
	actor.process_mode=Node.PROCESS_MODE_DISABLED
	assert(blink.get_blend_shape_value(0)==0.0,"Suspending a closing actor resets its eyelids")
	actor.process_mode=Node.PROCESS_MODE_INHERIT
	actor.blink_phase=0.0;actor.advance_blink(.08)
	actor.advance_blink(1.2)
	assert(blink.get_blend_shape_value(0)==0.0 and is_equal_approx(actor.blink_phase,-actor.blink_period),"Suspended browser frame resets rather than catching up blinks")
	actor.free()

func verify_imported_blink(actor, id: String) -> void:
	var label:=id.capitalize()
	assert(not actor.blink_targets.is_empty(),"The imported "+label+" skin must expose its verified Blink target")
	# Check the imported skin through the same regular _process entry point,
	# not a manual morph assignment or a synthetic model alone.
	actor.blink_phase=0.0
	actor._process(.03)
	for entry in actor.blink_targets:
		var weight: float=entry.mesh.get_blend_shape_value(entry.index)
		assert(weight>0.0 and weight<1.0,"Actual "+label+" Blink passes through its closing intermediate")
	actor._process(.05)
	for entry in actor.blink_targets:
		assert(entry.mesh.mesh.get_blend_shape_name(entry.index)=="Blink" and is_equal_approx(entry.mesh.get_blend_shape_value(entry.index),1.0),"Actual "+label+" Blink skin closes during cast processing")
	actor._process(.045)
	for entry in actor.blink_targets:
		var weight: float=entry.mesh.get_blend_shape_value(entry.index)
		assert(weight>0.0 and weight<1.0,"Actual "+label+" Blink passes through its reopening intermediate")
	actor._process(.08)
	for entry in actor.blink_targets:assert(entry.mesh.get_blend_shape_value(entry.index)==0.0,"Actual "+label+" Blink returns to neutral on its normal cadence")
	actor.blink_phase=0.0
	actor._process(.08)
	actor.hide()
	for entry in actor.blink_targets:assert(entry.mesh.get_blend_shape_value(entry.index)==0.0,"Actual "+label+" Blink skin opens when hidden")
	actor.show()
	actor.blink_phase=0.0
	actor._process(.08)
	paused=true
	for entry in actor.blink_targets:assert(entry.mesh.get_blend_shape_value(entry.index)==0.0,"Actual "+label+" Blink skin opens on scene-tree pause")
	paused=false
	actor.blink_phase=0.0
	actor._process(.08)
	actor.process_mode=Node.PROCESS_MODE_DISABLED
	for entry in actor.blink_targets:assert(entry.mesh.get_blend_shape_value(entry.index)==0.0,"Actual "+label+" Blink skin opens when processing is disabled")
	actor.process_mode=Node.PROCESS_MODE_INHERIT
	print("ACTUAL IMPORTED BLINK TARGETS ", label,": ",actor.blink_targets.size())

func verify_relaxed_stance(actor, id: String) -> void:
	actor.set_motion(false)
	actor.rest_arm_blend=0.0
	actor.sample_pose(0.0)
	var before_left: Vector3=actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftHand).origin
	var before_right: Vector3=actor.skeleton.get_bone_global_pose(actor.bone_ids.RightHand).origin
	var foot: Vector3=actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftFoot).origin
	var other_foot: Vector3=actor.skeleton.get_bone_global_pose(actor.bone_ids.RightFoot).origin
	actor.rest_arm_blend=1.0
	actor.sample_pose(0.0)
	var left_shift: float=before_left.distance_to(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftHand).origin)
	var right_shift: float=before_right.distance_to(actor.skeleton.get_bone_global_pose(actor.bone_ids.RightHand).origin)
	assert(maxf(left_shift,right_shift)>.004 and maxf(left_shift,right_shift)<.14,"A real restrained asymmetrical arm stance: "+id)
	assert(foot.distance_to(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftFoot).origin)<.001 and other_foot.distance_to(actor.skeleton.get_bone_global_pose(actor.bone_ids.RightFoot).origin)<.001,"Idle upper-body stance preserves planted feet: "+id)
	# Only these two user-reviewed identities have a specifically authored
	# forearm relaxation. Limit actual quaternion delta, not an abstract
	# profile value; all other actors preserve the original forearm rule.
	for side:String in ["LeftForeArm","RightForeArm"]:
		var index:int=actor.bone_ids[side]
		if id in ["masuka","rita"]:
			assert(actor.original_rotations.has(index),id+" owns the intended local resting forearm")
			var original:Quaternion=actor.original_rotations[index]
			var changed:Quaternion=actor.skeleton.get_bone_pose_rotation(index)
			assert(original.angle_to(changed)>.015 and original.angle_to(changed)<=.861,id+" bounded actual relaxed forearm delta")
		else:assert(not actor.original_rotations.has(index),"All other source forearms remain unmodified by resting posture")
	actor.set_motion(true)
	actor.sample_pose(.05)
	assert(actor.rest_arm_blend==0.0 and not actor.original_rotations.has(actor.bone_ids.LeftArm) and not actor.original_rotations.has(actor.bone_ids.RightArm) and not actor.original_rotations.has(actor.bone_ids.LeftForeArm) and not actor.original_rotations.has(actor.bone_ids.RightForeArm),"Walking owns the complete original arm pose: "+id)
	actor.set_activity("Work")
	actor.sample_pose(.30)
	assert(not actor.original_rotations.has(actor.bone_ids.LeftForeArm) and not actor.original_rotations.has(actor.bone_ids.RightForeArm),"Work keeps its source forearms: "+id)
	actor.set_motion(false)
	print("RELAXED CAST HAND SHIFTS ",id," ",left_shift," / ",right_shift)

func _initialize() -> void:
	call_deferred("verify")
func verify() -> void:
	verify_blink_timing()
	var cast = load("res://scripts/cast.gd").new()
	root.add_child(cast)
	cast.position = Vector3(8,0,-4)
	cast.setup("res://assets/characters/Player.glb")
	assert(cast.blink_targets.is_empty(),"An unsupported model remains untouched")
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
	# Directly behind a fixed speaker, the neck should release toward neutral
	# instead of mirroring its maximum comfortable side turn at atan2's seam.
	listener.global_position=cast.to_global(Vector3(4,1,0))
	cast.sample_pose(1.0)
	assert(cast.speaking_turn>.90,"A comfortable side glance must remain available")
	listener.global_position=cast.to_global(Vector3(.05,1,-4))
	cast.sample_pose(1.0)
	var rear_right: float=cast.speaking_turn
	var rear_right_head: Quaternion=cast.skeleton.get_bone_global_pose(cast.bone_ids.Head).basis.get_rotation_quaternion()
	listener.global_position=cast.to_global(Vector3(-.05,1,-4))
	cast.sample_pose(1.0)
	var rear_left: float=cast.speaking_turn
	var rear_left_head: Quaternion=cast.skeleton.get_bone_global_pose(cast.bone_ids.Head).basis.get_rotation_quaternion()
	print("REAR SEAM HEAD ANGLE ",rear_right_head.angle_to(rear_left_head)," rad; procedural turn ",rear_right," / ",rear_left)
	if absf(rear_right)>.10 or absf(rear_left)>.10 or absf(rear_right-rear_left)>.12 or rear_right_head.angle_to(rear_left_head)>.15:
		push_error("Rear listener seam must release the fixed head toward neutral: %s / %s" % [rear_right,rear_left])
		quit(1)
		return
	listener.global_position=cast.to_global(Vector3(2,1,4))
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
	verify_imported_blink(speaker,"dexter")
	# The authored idle has only minor arm motion. A planted upper-body
	# settle is visible in the loaded rig, holds a pose, and leaves feet
	# and document/walk/crouch ownership entirely unchanged.
	speaker.gesture_phase=0.0
	speaker.pose_clock=0.0
	speaker.idle_shift_blend=1.0
	speaker.posture_blend=1.0
	speaker.sample_pose(0.0)
	var upright_head: Vector3=speaker.view_origin()
	var foot_before: Vector3=speaker.skeleton.to_global(speaker.skeleton.get_bone_global_pose(speaker.bone_ids.LeftFoot).origin)
	var right_foot_before: Vector3=speaker.skeleton.to_global(speaker.skeleton.get_bone_global_pose(speaker.bone_ids.RightFoot).origin)
	speaker.pose_clock=3.0
	speaker.sample_pose(0.0)
	var leaned_head: Vector3=speaker.view_origin()
	var head_shift: float=absf(leaned_head.x-upright_head.x)
	assert(head_shift>.015 and head_shift<.08,"Quiet shift must move the real head perceptibly without exaggerating")
	print("QUIET STAND HEAD SHIFT ",head_shift," m; planted feet verified below")
	assert(foot_before.distance_to(speaker.skeleton.to_global(speaker.skeleton.get_bone_global_pose(speaker.bone_ids.LeftFoot).origin))<.001 and right_foot_before.distance_to(speaker.skeleton.to_global(speaker.skeleton.get_bone_global_pose(speaker.bone_ids.RightFoot).origin))<.001,"Planted idle stance leaves both feet anchored")
	assert(is_equal_approx(speaker.quiet_weight_shift(2.1,0.0),speaker.quiet_weight_shift(4.0,0.0)) and absf(speaker.quiet_weight_shift(0.0,0.0)-speaker.quiet_weight_shift(12.2,0.0))<.001 and speaker.quiet_weight_shift(8.5,0.0)<0.0,"Quiet shift settles on both sides and loops smoothly")
	speaker.set_attention_target(listener)
	speaker.sample_pose(1.5)
	assert(speaker.idle_shift_blend<.01,"Actual attention eases away from the waiting stance")
	speaker.set_attention_target()
	speaker.sample_pose(1.5)
	assert(speaker.idle_shift_blend>.99,"Quiet stance returns when attention is released")
	speaker.set_motion(true)
	speaker.sample_pose(.05)
	assert(speaker.idle_shift_blend==0.0,"Walking remains authoritative immediately")
	speaker.set_motion(false)
	speaker.crouch_amount=.5
	speaker.sample_pose(.05)
	assert(speaker.idle_shift_blend==0.0,"Crouch stance remains authoritative")
	speaker.crouch_amount=0.0
	# Restore the identity's deterministic phase for dialogue checks.
	speaker.gesture_phase=float("dexter".hash()%101)/101.0*TAU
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
	# Long recorded lines should not repeat the identical arm movement on
	# every beat. Keep the real imported hand still for a head-only beat,
	# while the actual head changes and another beat returns to arm emphasis.
	var neutral_hand: Vector3=speaker.skeleton.get_bone_global_pose(speaker.bone_ids.RightHand).origin
	var neutral_head: Quaternion=speaker.skeleton.get_bone_global_pose(speaker.bone_ids.Head).basis.get_rotation_quaternion()
	speaker.pose_clock=speaker.speech_started_at+speaker.gesture_interval+.4
	speaker.sample_pose(0.0)
	var nod_hand: Vector3=speaker.skeleton.get_bone_global_pose(speaker.bone_ids.RightHand).origin
	var nod_head: Quaternion=speaker.skeleton.get_bone_global_pose(speaker.bone_ids.Head).basis.get_rotation_quaternion()
	var nod_angle: float=neutral_head.angle_to(nod_head)
	if speaker.original_rotations.has(speaker.bone_ids.RightForeArm) or neutral_hand.distance_to(nod_hand)>.001 or nod_angle<.02:
		push_error("Second speech beat must move the real head without repeating the arm: %s / %s" % [neutral_hand.distance_to(nod_hand),nod_angle])
		quit(1)
		return
	speaker.pose_clock=speaker.speech_started_at+2.0*speaker.gesture_interval+.4
	speaker.sample_pose(0.0)
	var returned_hand: Vector3=speaker.skeleton.get_bone_global_pose(speaker.bone_ids.RightHand).origin
	assert(speaker.original_rotations.has(speaker.bone_ids.RightForeArm) and returned_hand.distance_to(neutral_hand)>.004,"Later speech returns to actual hand emphasis")
	assert(not speaker.original_rotations.has(speaker.bone_ids.LeftForeArm),"Gesture variety must preserve the other arm")
	print("SPEECH VARIETY actual nod angle ",nod_angle," rad; hand displacement ",returned_hand.distance_to(neutral_hand)," model units")
	speaker.set_motion(true)
	speaker.pose_clock=speaker.speech_started_at+.4
	speaker.sample_pose(.1)
	assert(not speaker.original_rotations.has(speaker.bone_ids.RightForeArm),"Conversation offsets never replace walking arm swing")
	speaker.set_motion(false)
	speaker.crouch_amount=.5
	speaker.pose_clock=speaker.speech_started_at+.4
	speaker.sample_pose(.1)
	assert(not speaker.original_rotations.has(speaker.bone_ids.RightForeArm),"Conversation arm gesture must not compete with crouch")
	speaker.crouch_amount=0.0
	speaker.set_motion(false)
	speaker.set_speaking(false)
	for frame in range(26):speaker._process(.05)
	assert(absf(speaker.gaze_pitch)<.001,"Returning to idle clears eye-line pitch")
	speaker.free()
	# Validate the physical reference, not just proximity to the character.
	var reader=load("res://scripts/cast.gd").new()
	root.add_child(reader)
	reader.setup_identity("debra")
	verify_imported_blink(reader,"debra")
	verify_relaxed_stance(reader,"debra")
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
	assert(reader.idle_shift_blend==0.0,"A seated paper pose never adds standing weight shift")
	reader.set_activity("Idle")
	assert(not reader.review_paper.visible,"Put paper away when leaving review")
	reader.free()
	# The initial player/reader checks already cover Dexter and Debra. Inspect
	# each remaining authored model sequentially, so only one additional
	# rig is alive at a time and the main-gallery cost isn't multiplied.
	for id in CAST_IDS:
		if id in ["dexter","debra"]:continue
		var candidate=load("res://scripts/cast.gd").new()
		root.add_child(candidate)
		candidate.setup_identity(id)
		verify_imported_blink(candidate,id)
		if id in ["batista","doakes","masuka","rita"]:verify_relaxed_stance(candidate,id)
		if id=="batista":
			candidate.set_activity("Talk")
			candidate.set_speaking(true,listener)
			candidate.sample_pose(.5)
			candidate.pose_clock=candidate.speech_started_at+.4
			candidate.sample_pose(0.0)
			assert(candidate.original_rotations.has(candidate.bone_ids.LeftForeArm) and not candidate.original_rotations.has(candidate.bone_ids.RightForeArm),"Batista retains his distinct preferred arm")
			candidate.pose_clock=candidate.speech_started_at+candidate.gesture_interval+.4
			candidate.sample_pose(0.0)
			assert(not candidate.original_rotations.has(candidate.bone_ids.LeftForeArm) and candidate.original_rotations.has(candidate.bone_ids.Head),"Batista also varies his speech gesture cadence")
		candidate.free()
	listener.free()
	quit(0 if success else 1)
