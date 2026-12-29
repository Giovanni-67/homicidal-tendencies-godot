extends Node3D
var animation: AnimationPlayer
var moving := false
var root_model: Node3D
var pose_elapsed := 0.0
var activity := "Idle"
var movement_interval := 0.0
var skeleton: Skeleton3D
var bone_ids: Dictionary = {}
var original_rotations: Dictionary = {}
var rest_position := Vector3.ZERO
var crouch_amount := 0.0
var sampled_crouch_amount := 0.0
var crouch_target := false
var speaking := false
var seated := false
var speaking_turn := 0.0
var gaze_pitch := 0.0
var gesture_side := "Right"
var gesture_interval := 3.2
var listening_nod := 0.035
var speech_started_at := -10.0
var speech_blend := 0.0
var gesture_energy := .72
var gesture_phase := 0.0
var posture_pitch := 0.0
var posture_head_roll := 0.0
var posture_blend := 0.0
var idle_shift_blend := 0.0
var rest_arm_blend := 0.0
var rest_left := Vector3.ZERO
var rest_right := Vector3.ZERO
var rest_left_forearm := Vector3.ZERO
var rest_right_forearm := Vector3.ZERO
var breathing_phase := 0.0
var look_target: Node3D
var attention_target: Node3D
var attention_blend := 0.0
var quiet_attention_started := -10.0
var pose_clock := 0.0
var blink_targets: Array[Dictionary]=[]
var blink_seed: int=0
var blink_sequence: int=0
var blink_period:=0.0
var blink_phase:=0.0
var blink_weight:=0.0
const BLINK_DURATION:=.195
var review_paper: MeshInstance3D
var station_review_display: Node3D
var station_review_blend := 0.0
static var review_form_mesh: ArrayMesh
static var matthews_suit_map: Texture2D
static var matthews_suit_map_attempted := false
const FORMAL_SUIT_ATLAS="res://assets/cast/textures/clothes-male_elegantsuit01.png"
const TIE_ATLAS_BOUNDS=Rect2i(365,75,61,116)
func _process(delta: float) -> void:
	if animation==null:
		if not blink_targets.is_empty():advance_blink(delta)
		return
	pose_clock += delta
	crouch_amount = move_toward(crouch_amount,1.0 if crouch_target else 0.0,delta*5)
	root_model.position = rest_position + Vector3(0,-.43 if seated else -.45*crouch_amount,0)
	# Keep quiet background actors staggered. Conversations, documents and
	# crouch transitions need faster samples so they don't visibly step.
	var expressive := speaking or activity in ["Talk","Review"] or speech_blend > .015 or absf(speaking_turn) > .015 or absf(gaze_pitch) > .015 or is_instance_valid(attention_target) or attention_blend>.015
	var interval := movement_interval if moving else (1.0/24.0 if expressive or sampled_crouch_amount != crouch_amount else .1)
	pose_elapsed += delta
	if pose_elapsed >= interval:
		sample_pose(maxf(0,pose_elapsed))
		pose_elapsed=0
	if not blink_targets.is_empty():advance_blink(delta)

static func blink_interval(seed: int, sequence: int) -> float:
	# Stable per identity and cycle. Neither the random number generator nor
	# the animation sampling cadence participates in this independent timing.
	return 3.0+float(posmod(hash(str(seed)+":"+str(sequence)),3001))*.001

static func blink_envelope(elapsed: float) -> float:
	if elapsed<0.0 or elapsed>=BLINK_DURATION:return 0.0
	if elapsed<.07:return smoothstep(0.0,.07,elapsed)
	if elapsed<.09:return 1.0
	return 1.0-smoothstep(.09,BLINK_DURATION,elapsed)

func discover_blink(model: Node3D, seed: int) -> void:
	# A blink exists only when imported skin explicitly exposes the verified
	# target. No eye-rotation, material or face deformation is fabricated.
	blink_targets.clear()
	blink_seed=seed;blink_sequence=0
	for visual in model.find_children("*","MeshInstance3D",true,false):
		if not visual.mesh is ArrayMesh:continue
		for i in visual.mesh.get_blend_shape_count():
			if visual.mesh.get_blend_shape_name(i)!="Blink":continue
			blink_targets.append({"mesh":visual,"index":i})
			visual.set_blend_shape_value(i,0.0)
	if blink_targets.is_empty():return
	blink_period=blink_interval(blink_seed,blink_sequence)
	blink_phase=-blink_period
	blink_weight=0.0
	if not visibility_changed.is_connected(blink_visibility_changed):
		visibility_changed.connect(blink_visibility_changed)

func write_blink(value: float) -> void:
	# There is no per-frame morph upload while the face is between blinks.
	if is_equal_approx(value,blink_weight):return
	blink_weight=value
	for entry in blink_targets:
		if is_instance_valid(entry.mesh):
			entry.mesh.set_blend_shape_value(entry.index,value)

func reset_blink() -> void:
	if blink_targets.is_empty():return
	blink_phase=-blink_period
	write_blink(0.0)

func blink_visibility_changed() -> void:
	if not is_visible_in_tree():reset_blink()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_DISABLED]:
		reset_blink()

func advance_blink(delta: float) -> void:
	if not is_visible_in_tree() or not can_process() or not is_processing() or delta>1.0:
		# Inactive/hidden models never resume in a half-closed pose, including
		# after an unusually long suspended browser frame.
		reset_blink()
		return
	blink_phase+=maxf(0.0,delta)
	if blink_phase>=BLINK_DURATION:
		blink_sequence+=1
		blink_period=blink_interval(blink_seed,blink_sequence)
		blink_phase-=blink_period
	write_blink(blink_envelope(blink_phase))
static func profile(id: String) -> Dictionary:
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/cast.json"))
	for item in roster:
		if item.id == id: return item
	assert(false,"Unknown Miami Metro cast identity: "+id)
	return {}
func setup_identity(id: String) -> void:
	var record := profile(id)
	set_meta("cast_id",id)
	# Distinct, restrained rhythms from the cast identity rather than
	# synchronized procedural gestures. These are not facial or voice likenesses.
	gesture_phase = float(id.hash()%101)/101.0*TAU
	match id:
		"debra","masuka": gesture_energy=1.0
		"batista","quinn","rita": gesture_energy=.82
		"lundy","matthews","harry","doakes","dexter": gesture_energy=.56
	# Some colleagues punctuate a thought with their hands. Others are
	# deliberately more measured: avoid synchronized, continuous talking loops.
	match id:
		"debra","masuka": gesture_interval=2.25;listening_nod=.045
		"batista","rita": gesture_interval=3.1;listening_nod=.055;gesture_side="Left"
		"quinn": gesture_interval=3.6;gesture_side="Left"
		"dexter","harry","lundy": gesture_interval=4.4;listening_nod=.028
		"doakes","matthews": gesture_interval=5.2;listening_nod=.018
	# The imported profiles already define reference-led body shapes and
	# costumes. Add only small differences in upper-body stance, not stature.
	match id:
		"dexter": posture_pitch=.020;posture_head_roll=-.012
		"debra": posture_pitch=.028;posture_head_roll=.022
		"masuka": posture_pitch=.042;posture_head_roll=-.022
		"doakes": posture_pitch=-.026;posture_head_roll=0.0
		"batista": posture_pitch=.012;posture_head_roll=.032
		"matthews": posture_pitch=-.040;posture_head_roll=.0
		"quinn": posture_pitch=-.012;posture_head_roll=-.034
		"rita": posture_pitch=.014;posture_head_roll=.035
		"lundy": posture_pitch=.028;posture_head_roll=.012
		"harry": posture_pitch=-.018;posture_head_roll=.018
	# Give the most visible colleagues different relaxed shoulder/arm
	# positions. These are target vectors for the existing rig, not new
	# animations, props, or fixed hand placement through a body.
	match id:
		"debra": rest_left=Vector3(.19,-1,.07);rest_right=Vector3(-.11,-1,.25)
		"batista": rest_left=Vector3(.15,-1,.24);rest_right=Vector3(-.24,-1,.05)
		"doakes": rest_left=Vector3(.13,-1,.09);rest_right=Vector3(-.16,-1,.12)
		"masuka":
			rest_left=Vector3(.22,-1,.16);rest_right=Vector3(-.14,-1,.07)
			rest_left_forearm=Vector3(.07,-1,.12);rest_right_forearm=Vector3(.12,-.67,.74)
		"rita":
			rest_left=Vector3(.14,-1,.23);rest_right=Vector3(-.19,-1,.04)
			rest_left_forearm=Vector3(-.12,-.62,.78);rest_right_forearm=Vector3(-.09,-1,.16)
	breathing_phase=gesture_phase*1.31
	setup(record.model,record.height)
	apply_material_finish(id)
	if id in ["batista","debra","masuka","doakes","matthews"]:
		review_paper=MeshInstance3D.new()
		review_paper.mesh=get_review_form_mesh()
		review_paper.visible=false
		add_child(review_paper)

static func get_review_form_mesh() -> ArrayMesh:
	if review_form_mesh != null: return review_form_mesh
	# One reusable two-sided sheet, with a slight bow between the grip points.
	# The reader sees the printed side; the blank reverse faces passersby.
	var image := Image.create_empty(128,128,false,Image.FORMAT_RGB8)
	image.fill(Color("eee8d8"))
	var ink := Color("46565d")
	var rule := Color("8f9690")
	image.fill_rect(Rect2i(8,9,48,5),ink)
	image.fill_rect(Rect2i(8,17,79,2),rule)
	image.fill_rect(Rect2i(95,8,23,11),rule)
	image.fill_rect(Rect2i(97,10,19,7),Color("eee8d8"))
	for row in range(4):
		image.fill_rect(Rect2i(8,30+row*8,23,2),ink)
		image.fill_rect(Rect2i(35,31+row*8,81,1),rule)
	for row in range(5): image.fill_rect(Rect2i(8,75+row*7,108,1),rule)
	image.generate_mipmaps()
	var finish := StandardMaterial3D.new()
	finish.albedo_texture=ImageTexture.create_from_image(image)
	finish.roughness=.97
	finish.metallic_specular=.16
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(finish)
	for reverse in [false,true]:
		for column in range(4):
			# Clockwise from the printed (+Y) side. Reverse winding on the back.
			var corners := [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
			if reverse: corners.reverse()
			for corner: Vector2 in corners:
				var across := (column+corner.x)*.25
				var x := across-.5
				var lift := .004*(1.0-4.0*x*x)
				var normal := Vector3(.032*x/.216,1,0).normalized()
				surface.set_normal(-normal if reverse else normal)
				surface.set_uv(Vector2(.985,.985) if reverse else Vector2(1.0-across,1.0-corner.y))
				surface.add_vertex(Vector3(.216*x,lift,(corner.y-.5)*.279))
	review_form_mesh=surface.commit()
	return review_form_mesh

static func review_grip(left: Vector3,right: Vector3) -> Transform3D:
	# Hands are posed in actor space. Track both wrists, so the page also
	# turns when a seated reader looks up and rotates their torso to speak.
	var span := left-right
	if span.x<0: span=-span
	var across := span.normalized() if span.length_squared()>.0001 else Vector3.RIGHT
	var page_up := Vector3(0,.72,-.69)
	var lengthwise := across.cross(page_up)
	if lengthwise.length_squared()<.001: return Transform3D(Basis.IDENTITY,(left+right)*.5)
	lengthwise=lengthwise.normalized()
	var normal := lengthwise.cross(across).normalized()
	var grip := (left+right)*.5 + normal*.004 + lengthwise*.044
	return Transform3D(Basis(across,normal,lengthwise),grip)

static func recolor_matthews_tie_image(source: Image) -> Image:
	# The standard suit already includes a correctly fitted patterned tie.
	# Only the blue/purple pixels in the pinned atlas's tie island are
	# recolored burgundy; the white stripes, collar and source art are retained.
	if source==null or source.is_empty() or source.get_size()!=Vector2i(1024,1024):return null
	var result: Image=source.duplicate()
	if result.is_compressed() and result.decompress()!=OK:return null
	var changed:=false
	for y in range(TIE_ATLAS_BOUNDS.position.y,TIE_ATLAS_BOUNDS.end.y):
		for x in range(TIE_ATLAS_BOUNDS.position.x,TIE_ATLAS_BOUNDS.end.x):
			var pixel:=result.get_pixel(x,y)
			if pixel.h<.55 or pixel.h>.83 or pixel.s<.10 or pixel.b-pixel.r<.018 or pixel.b-pixel.g<.018:continue
			result.set_pixel(x,y,Color.from_hsv(.96,clampf(pixel.s+.24,.40,.70),pixel.v,pixel.a))
			changed=true
	if not changed:return null
	if result.has_mipmaps():result.generate_mipmaps()
	return result
static func matthews_tie_texture(source: Texture2D) -> Texture2D:
	# Do not tint unknown UV maps or allocate a new texture on every actor.
	if source==null or source.resource_path!=FORMAL_SUIT_ATLAS:return source
	if not matthews_suit_map_attempted:
		matthews_suit_map_attempted=true
		var recolored:=recolor_matthews_tie_image(source.get_image())
		if recolored!=null:matthews_suit_map=ImageTexture.create_from_image(recolored)
	# Even if import/readback is unavailable, retain the fitted navy striped
	# tie as a clean fallback instead of resurrecting the floating polygon.
	return matthews_suit_map if is_instance_valid(matthews_suit_map) else source
func apply_material_finish(id: String) -> void:
	# Keep the approved skin, garment colors and authored texture maps.
	# Local overrides distinguish cloth, polished hardware, and hair without
	# mutating the shared imported resources or adding texture downloads.
	var finishes: Dictionary={}
	for mesh in root_model.find_children("*","MeshInstance3D",true,false):
		for surface in range(mesh.mesh.get_surface_count()):
			var original: Material=mesh.get_active_material(surface)
			if not original is StandardMaterial3D:continue
			# The offline generator added a second rigid, flat tie over the
			# skinned suit. It floats in profile; suppress only that duplicate.
			if id in ["matthews","lundy"] and original.resource_name=="tie" and mesh.mesh.get_surface_count()==1:
				mesh.hide()
				continue
			var key:=original.get_instance_id()
			if not finishes.has(key):
				var finish: StandardMaterial3D=original.duplicate()
				match original.resource_name:
					"skin":
						# Preserve each authored skin color/texture. Vary reflectance
						# subtly rather than baking artificial complexion changes.
						finish.roughness=.80 if id in ["masuka","rita"] else .69
						finish.metallic_specular=.17 if id in ["masuka","rita"] else .28 if id in ["debra","doakes"] else .31
					"eyes": finish.roughness=.30;finish.metallic_specular=.40
					"hair": finish.roughness=.63 if id=="rita" else .46 if id=="debra" else .56;finish.metallic_specular=.24 if id=="rita" else .33
					"eyebrows": finish.roughness=.86;finish.metallic_specular=.22
					"shirt","shirt-placket","undershirt":
						finish.roughness=.92 if id in ["dexter","doakes","harry"] else .84
						finish.metallic_specular=.26
					"trousers": finish.roughness=.90;finish.metallic_specular=.24
					"formal-suit":
						finish.roughness=.82;finish.metallic_specular=.28
						if id=="matthews":finish.albedo_texture=matthews_tie_texture(original.albedo_texture)
					"dress":
						finish.roughness=.86 if id=="rita" else .78
						finish.metallic_specular=.25 if id=="rita" else .30
					"hat":
						finish.roughness=.93;finish.metallic_specular=.21
						# The Godot glTF importer retains Batista's COLOR_0 array
						# but leaves vertex-color albedo disabled on this material.
						# The authored ribbon uses linear vertex colors, not a
						# second hat/texture; preserve its tint on this hat only.
						if id=="batista":
							var colors=mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
							if colors is PackedColorArray and not colors.is_empty():
								finish.vertex_color_use_as_albedo=true
								finish.vertex_color_is_srgb=false
					"tie": finish.roughness=.63;finish.metallic_specular=.38
					"detective-shield": finish.metallic=.54;finish.roughness=.35
					"glasses-frame": finish.roughness=.38
					"shoes":
						finish.roughness=.49 if id in ["matthews","lundy"] else .72
						finish.metallic_specular=.33
					"ID-holder": finish.roughness=.58
					"ID-card","ID-header","ID-photo-field": finish.roughness=.62
					"ID-lanyard": finish.roughness=.90
					"shirt-button": finish.roughness=.60
					_: continue
				finishes[key]=finish
			mesh.set_surface_override_material(surface,finishes[key])

func setup(path: String, height: float = 1.78) -> void:
	root_model = load(path).instantiate()
	add_child(root_model)
	discover_blink(root_model,String(get_meta("cast_id",path)).hash())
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
	rest_position = root_model.position
	var rigs := root_model.find_children("*","Skeleton3D",true,false)
	if not rigs.is_empty():
		skeleton = rigs[0]
		for i in skeleton.get_bone_count(): bone_ids[skeleton.get_bone_name(i).trim_prefix("mixamorig_").trim_prefix("mixamorig:")] = i
	var players := root_model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty(): animation = players[0]
	if animation!=null:
		animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		pose_elapsed=-float(get_instance_id()%7)*(.1/7)
	set_motion(false)
func set_motion(walking: bool) -> void:
	set_activity("Walk" if walking else "Idle")
func set_activity(value: String) -> void:
	if value==activity and animation!=null and not animation.current_animation.is_empty():return
	if value!=activity:
		# Discard the idle sampling delay when a character starts moving.
		pose_elapsed=0
	activity=value;moving=value=="Walk"
	if is_instance_valid(review_paper):review_paper.visible=false
	if animation == null: return
	var wanted := value.to_lower()
	for name in animation.get_animation_list():
		if wanted in name.to_lower():
			animation.get_animation(name).loop_mode = Animation.LOOP_LINEAR
			if animation.current_animation != name: animation.play(name, .26 if moving else .19)
			return

func seat_for_review() -> void:
	seated = true
	set_activity("Review")
	root_model.position = rest_position + Vector3.DOWN*.43
	sample_pose(.2)

func set_crouch(value: bool) -> void:
	crouch_target = value
func view_origin() -> Vector3:
	# Conversation targets use the posed head, not the character body at the floor.
	if is_instance_valid(skeleton) and bone_ids.has("Head"):
		return skeleton.to_global(skeleton.get_bone_global_pose(bone_ids.Head).origin)+Vector3.UP*.08
	return global_position+Vector3.UP*1.6

func cue_quiet_attention() -> void:
	quiet_attention_started=pose_clock

static func quiet_attention_weight(seconds: float)->float:
	return smoothstep(0.0,.22,seconds)*(1.0-smoothstep(.42,1.05,seconds))

func set_attention_target(listener: Node3D = null) -> void:
	# Nearby players can attract a silent reader's attention. Do not assign
	# or clear audio-owned speaking focus here.
	# The fixed apartment actor and Masuka should acknowledge a newly
	# acquired listener once. Repeated routine updates and short panel
	# replacements must not create a distracting nod loop.
	if is_instance_valid(listener) and listener!=attention_target and not is_instance_valid(look_target) and get_meta("cast_id","") in ["masuka","rita"] and pose_clock-quiet_attention_started>2.5:
		cue_quiet_attention()
	attention_target=listener

func set_speaking(value: bool, listener: Node3D = null) -> void:
	if value and not speaking and speech_blend<.22: speech_started_at=pose_clock
	speaking = value
	look_target = listener if value else null
func sample_pose(elapsed: float) -> void:
	# Some clips leave forearms, feet and spine unkeyed. Undo only our own
	# procedural offsets before sampling so those bones never accumulate drift.
	for index in original_rotations:
		skeleton.set_bone_pose_rotation(index,original_rotations[index])
	original_rotations.clear()
	animation.advance(elapsed)
	apply_pose(elapsed)
	sampled_crouch_amount=crouch_amount

func rotate_pose(bone: String, axis: Vector3, angle: float) -> void:
	if is_zero_approx(angle) or not bone_ids.has(bone): return
	var index: int = bone_ids[bone]
	if not original_rotations.has(index): original_rotations[index] = skeleton.get_bone_pose_rotation(index)
	var parent := skeleton.get_bone_parent(index)
	var parent_basis := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var extra := parent_basis.inverse()*Basis(axis,angle)*parent_basis
	skeleton.set_bone_pose_rotation(index,extra.get_rotation_quaternion()*skeleton.get_bone_pose_rotation(index))
func point_arm(joint: String, next: String, direction: Vector3) -> void:
	if not bone_ids.has(joint) or not bone_ids.has(next): return
	var natural := skeleton.get_bone_global_pose(bone_ids[next]).origin - skeleton.get_bone_global_pose(bone_ids[joint]).origin
	if natural.length_squared()<.000001:return
	var arc := Quaternion(natural.normalized(),direction.normalized())
	if arc.get_angle()>.0001: rotate_pose(joint,arc.get_axis(),arc.get_angle())

func relax_upper_arm(side: String, direction: Vector3, blend: float) -> void:
	if direction.is_zero_approx() or blend<=.001:return
	var joint:=side+"Arm"
	var next:=side+"ForeArm"
	if not bone_ids.has(joint) or not bone_ids.has(next):return
	var natural := skeleton.get_bone_global_pose(bone_ids[next]).origin-skeleton.get_bone_global_pose(bone_ids[joint]).origin
	if natural.length_squared()<.000001:return
	var arc:=Quaternion(natural.normalized(),direction.normalized())
	# Limited additive shoulder adjustment: the source animation still owns
	# the elbow and hand. A small target angle avoids swinging through torso.
	if arc.get_angle()>.0001:rotate_pose(joint,arc.get_axis(),minf(.19,arc.get_angle())*blend)

# The old source clip bent both elbows by effectively identical amounts
# (native measured <0.01 degree difference throughout quiet idle). A
# bounded, role-specific relaxed forearm lets one hand rest and the other
# remain expressive. No changes to walking, held documents, or legs.
func relax_forearm(side:String,direction:Vector3,blend:float)->void:
	if direction.is_zero_approx() or blend<=.001:return
	var joint:=side+"ForeArm"
	var next:=side+"Hand"
	if not bone_ids.has(joint) or not bone_ids.has(next):return
	var natural:=skeleton.get_bone_global_pose(bone_ids[next]).origin-skeleton.get_bone_global_pose(bone_ids[joint]).origin
	if natural.length_squared()<.000001:return
	var arc:=Quaternion(natural.normalized(),direction.normalized())
	# Keep most of the authored gesture on the speaking hand.
	var strength:=blend*(1.0-.45*speech_blend if side==gesture_side and speaking else 1.0)
	if arc.get_angle()>.0001:rotate_pose(joint,arc.get_axis(),minf(.86,arc.get_angle())*strength)

static func quiet_weight_shift(time: float,phase: float) -> float:
	# Deliberate settle/hold/settle, not a constant rocking motion. The
	# closed curve has flat endpoints and is sampled on the idle budget.
	var seconds := fposmod(time+phase,12.2)
	if seconds<1.9:return smoothstep(0.0,1.9,seconds)
	if seconds<4.2:return 1.0
	if seconds<6.0:return 1.0-smoothstep(4.2,6.0,seconds)
	if seconds<7.9:return -.8*smoothstep(6.0,7.9,seconds)
	if seconds<10.1:return -.8
	return -.8*(1.0-smoothstep(10.1,12.2,seconds))
static func station_review_weight(time: float) -> float:
	# Read the paper first; dwell on the actual workstation display briefly,
	# then return to the document. The endpoints are continuous.
	var phase := fposmod(time,12.0)
	return smoothstep(5.0,5.8,phase)*(1.0-smoothstep(7.8,8.6,phase))
func apply_pose(elapsed: float) -> void:
	if skeleton == null: return
	# Additive pose offsets run only at the staggered sample rate.
	for side in ["Left","Right"]:
		# Local forward is +Z. Rotate thighs forward and shins back toward the floor.
		if seated or crouch_amount > 0:
			rotate_pose(side+"UpLeg",Vector3.RIGHT,-1.51 if seated else -1.12*crouch_amount)
			rotate_pose(side+"Leg",Vector3.RIGHT,1.51 if seated else 2.12*crouch_amount)
			if not seated: rotate_pose(side+"Foot",Vector3.RIGHT,-crouch_amount)
	var reading := activity == "Review" and is_instance_valid(review_paper)
	var reviewing_display := seated and reading and is_instance_valid(station_review_display) and not moving and not speaking and not is_instance_valid(look_target) and not is_instance_valid(attention_target)
	station_review_blend=lerpf(station_review_blend,station_review_weight(pose_clock) if reviewing_display else 0.0,1.0-exp(-elapsed*5.0)) if seated and reading else 0.0
	# Character posture fades away during walk, crouch and document handling
	# so authored movement, feet and paper alignment remain authoritative.
	var posture_target := 1.0 if not moving and not seated and activity!="Review" and crouch_amount<.01 else 0.0
	posture_blend=lerpf(posture_blend,posture_target,1.0-exp(-elapsed*5.0))
	rotate_pose("Spine1",Vector3.RIGHT,.13*crouch_amount + (.09 if reading else 0.0) + posture_pitch*posture_blend)
	rotate_pose("Head",Vector3.FORWARD,posture_head_roll*posture_blend)
	# Planted feet and seated/document poses remain authoritative. Quiet
	# standing coworkers settle into a slight side lean, pause, and return;
	# upper-body counterbalance keeps the head approximately level. Fade
	# away as the listener approaches instead of adding a second gesture.
	var planted := not moving and not seated and not reading and crouch_amount<.01
	var quietly_waiting := planted and activity=="Idle" and not speaking and not is_instance_valid(look_target) and not is_instance_valid(attention_target)
	idle_shift_blend=lerpf(idle_shift_blend,1.0 if quietly_waiting else 0.0,1.0-exp(-elapsed*3.8)) if planted else 0.0
	var weight_shift := quiet_weight_shift(pose_clock,gesture_phase*1.7)*(.065+.018*gesture_energy)*idle_shift_blend
	rotate_pose("Spine1",Vector3.FORWARD,weight_shift)
	rotate_pose("Head",Vector3.FORWARD,-weight_shift*.72)
	# Background actors keep their source footsteps/reading entirely intact.
	# During quiet standing or conversation, asymmetry and a slow small
	# upper-body breath keep the shared base stance from reading as copies.
	var relaxed := planted and activity in ["Idle","Talk"] and not reading
	rest_arm_blend=lerpf(rest_arm_blend,1.0 if relaxed else 0.0,1.0-exp(-elapsed*4.5)) if planted else 0.0
	if relaxed:
		relax_upper_arm("Left",rest_left,rest_arm_blend)
		relax_upper_arm("Right",rest_right,rest_arm_blend)
		relax_forearm("Left",rest_left_forearm,rest_arm_blend)
		relax_forearm("Right",rest_right_forearm,rest_arm_blend)
		if not rest_left.is_zero_approx():
			var breath := sin(pose_clock*1.35+breathing_phase)*.013*rest_arm_blend
			rotate_pose("Spine2",Vector3.RIGHT,breath)
			rotate_pose("Head",Vector3.RIGHT,-breath*.42)
	# When a body is already being reoriented by the routine, allow only
	# the smaller residual head movement. Fixed readers and staff can
	# turn further without changing their feet or collision.
	var turn := 0.0
	var pitch := 0.0
	var focus := look_target if is_instance_valid(look_target) else attention_target
	var facing_listener := is_instance_valid(focus) and not moving
	attention_blend=lerpf(attention_blend,1.0 if facing_listener else 0.0,1.0-exp(-elapsed*5.0))
	if facing_listener:
		var eye_point := focus.global_position
		if focus.has_method("view_origin"): eye_point=focus.view_origin()
		var toward := to_local(eye_point)
		var head := to_local(skeleton.to_global(skeleton.get_bone_global_pose(bone_ids.Head).origin)) if bone_ids.has("Head") else Vector3(0,1.6,0)
		var ray := toward-head
		var residual_limit := .32 if has_meta("routine_controlled") else 1.03
		var target_yaw := atan2(ray.x,ray.z)
		# At a fixed station a person can't track someone directly behind
		# without moving their feet. Ease the head back to neutral beyond an
		# over-the-shoulder glance; avoid snapping between +/- limits at pi.
		var rear_visibility := 1.0-smoothstep(deg_to_rad(100.0),deg_to_rad(165.0),absf(target_yaw))
		turn = clampf(target_yaw,-residual_limit,residual_limit)*rear_visibility
		pitch = clampf(atan2(-ray.y,maxf(.25,Vector2(ray.x,ray.z).length()))*.60,-.32,.32)*rear_visibility
	speaking_turn = lerpf(speaking_turn,turn,1.0-exp(-elapsed*6.0))
	gaze_pitch = lerpf(gaze_pitch,pitch,1.0-exp(-elapsed*5.0))
	if absf(speaking_turn)>.001:
		if has_meta("routine_controlled"):
			rotate_pose("Neck",Vector3.UP,speaking_turn*.36)
			rotate_pose("Head",Vector3.UP,speaking_turn*.64)
		else:
			rotate_pose("Spine2",Vector3.UP,speaking_turn*.36)
			rotate_pose("Head",Vector3.UP,speaking_turn*.64)

	# Use separated gesture beats instead of oscillating every joint for
	# the full duration of a sentence. No phoneme/eye animation is implied.
	var speaking_target := 1.0 if speaking else 0.0
	speech_blend = lerpf(speech_blend,speaking_target,1.0-exp(-elapsed*7.0))
	var phase := pose_clock+gesture_phase
	var emphasis := speech_blend*gesture_energy
	var time_in_line := pose_clock-speech_started_at
	var beat := fposmod(time_in_line,gesture_interval)
	var beat_strength := sin(PI*clampf(beat/.85,0.0,1.0))
	# Long lines alternate the first explanatory gesture, a head-only
	# acknowledgment, and a smaller arm emphasis. Identity still owns
	# timing, intensity and preferred arm; no speech content is inferred.
	var beat_kind := maxi(0,floori(time_in_line/gesture_interval))%3
	if emphasis>.001:
		rotate_pose("Head",Vector3.RIGHT,(.085 if beat_kind==1 else .065)*emphasis*beat_strength)
		if beat_kind!=1 and not reading and not moving and crouch_amount<.01:
			# A small coordinated shoulder/elbow emphasis reads as a human
			# conversational movement instead of an isolated wrist twitch.
			# Only Masuka's existing speaking hand is changed; the other arm,
			# paused beats, locomotion and evidence-holding remain untouched.
			if get_meta("cast_id","")=="masuka":
				rotate_pose(gesture_side+"Arm",Vector3.RIGHT,(-.07 if beat_kind==2 else -.12)*emphasis*beat_strength)
				rotate_pose(gesture_side+"ForeArm",Vector3.RIGHT,(-.21 if beat_kind==2 else -.32)*emphasis*beat_strength)
			else:
				rotate_pose(gesture_side+"ForeArm",Vector3.RIGHT,(-.10 if beat_kind==2 else -.14)*emphasis*beat_strength)
			rotate_pose("Head",Vector3.FORWARD,.025*emphasis*beat_strength)
	elif not moving and not reading:
		if activity=="Talk":
			var pause := fposmod(phase,5.7)
			var nod := listening_nod*sin(PI*clampf(pause/.62,0.0,1.0))
			rotate_pose("Head",Vector3.RIGHT,nod)
		else:
			rotate_pose("Head",Vector3.UP,sin(phase*.45)*.035)
	if facing_listener and not moving:
		# A restrained one-shot acknowledgement, not speech or lip-sync.
		rotate_pose("Head",Vector3.RIGHT,.115*quiet_attention_weight(pose_clock-quiet_attention_started))
	if not reading:
		rotate_pose("Neck",Vector3.RIGHT,gaze_pitch*.30)
		rotate_pose("Head",Vector3.RIGHT,gaze_pitch*.70)

	if reading:
		# Masuka is still holding the actual evidence sheet while listening
		# to Dexter. Lower it gently instead of freezing both elbows at their
		# reading angle. The shared grip resolves from both real hands below;
		# no detached prop, foot motion, or new collision/route state.
		var page_attention:=maxf(attention_blend,speech_blend) if get_meta("cast_id","")=="masuka" and not seated else 0.0
		for side in ["Left","Right"]:
			var sign_x := 1.0 if side == "Left" else -1.0
			point_arm(side+"Arm",side+"ForeArm",Vector3(.15*sign_x,-1,.35))
			point_arm(side+"ForeArm",side+"Hand",Vector3(-.45*sign_x,lerpf(.35,-.16,page_attention),1))
		# Resolve the paper position after all spine/arm offsets, not before
		# the head turn. This keeps the prop attached during spoken exchanges.
		if bone_ids.has("LeftHand") and bone_ids.has("RightHand"):
			var left := to_local(skeleton.to_global(skeleton.get_bone_global_pose(bone_ids.LeftHand).origin))
			var right := to_local(skeleton.to_global(skeleton.get_bone_global_pose(bone_ids.RightHand).origin))
			review_paper.transform=review_grip(left,right)
			review_paper.visible=true
		# Follow the actual height of the held page, not a single fixed nod
		# for both seated and standing readers. Eyes have no animation bones;
		# use only a comfortable portion of the look angle in the neck/head.
		if bone_ids.has("Head") and review_paper.visible:
			var head := to_local(skeleton.to_global(skeleton.get_bone_global_pose(bone_ids.Head).origin))
			var to_sheet := review_paper.position-head
			var downward := atan2(-to_sheet.y,Vector2(to_sheet.x,to_sheet.z).length())
			var page_pitch := clampf(downward*.65,.10,.52)
			if is_instance_valid(station_review_display) and station_review_blend>.001:
				var to_display := to_local(station_review_display.global_position)-head
				# A real display must be within comfortable forward view. No
				# arbitrary target or fake keyboard movement is inferred.
				if to_display.z>.3 and to_display.length()<2.0:
					var display_pitch := clampf(atan2(-to_display.y,Vector2(to_display.x,to_display.z).length())*.65,-.20,.52)
					page_pitch=lerpf(page_pitch,display_pitch,station_review_blend)
			var reading_pitch := lerpf(page_pitch,gaze_pitch,maxf(attention_blend,speech_blend))
			var neck_share := .28 if bone_ids.has("Neck") else 0.0
			rotate_pose("Neck",Vector3.RIGHT,reading_pitch*neck_share)
			rotate_pose("Head",Vector3.RIGHT,reading_pitch*(1.0-neck_share))

func skin_bounds(mesh: MeshInstance3D) -> AABB:
	# Skinned rendering uses skeleton-space transforms; multiplying the visual
	# AABB by the mesh's 0.01 armature scale again produces a 100x size error.
	var skeleton: Skeleton3D = mesh.get_node(mesh.skeleton)
	var first := true
	var result := AABB()
	var relative: Transform3D = global_transform.affine_inverse() * skeleton.global_transform
	# The skeleton holds one pose throughout this synchronous fit. Reuse each
	# bind across vertices and surfaces, but never across poses or instances.
	var bind_poses: Array[Transform3D] = []
	var seen_binds := PackedByteArray()
	bind_poses.resize(mesh.skin.get_bind_count())
	seen_binds.resize(bind_poses.size())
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
				if seen_binds[bind] == 0:
					var bone: int = mesh.skin.get_bind_bone(bind)
					if bone < 0: bone = skeleton.find_bone(mesh.skin.get_bind_name(bind))
					bind_poses[bind] = skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind)
					seen_binds[bind] = 1
				vertex += (bind_poses[bind] * vertices[index]) * weights[offset]
			vertex = relative * vertex
			if first: result = AABB(vertex,Vector3.ZERO); first = false
			else: result = result.expand(vertex)
	return result
