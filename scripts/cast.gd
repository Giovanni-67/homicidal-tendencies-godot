extends Node3D
var animation: AnimationPlayer
var moving := false
var root_model: Node3D
var idle_elapsed := 0.0
var activity := "Idle"
var movement_interval := 0.0
var movement_elapsed := 0.0
var skeleton: Skeleton3D
var bone_ids: Dictionary = {}
var original_rotations: Dictionary = {}
var rest_position := Vector3.ZERO
var crouch_amount := 0.0
var crouch_target := false
var speaking := false
var seated := false
var speaking_turn := 0.0
var look_target: Node3D
var pose_clock := 0.0
var review_paper: MeshInstance3D
func _process(delta: float) -> void:
	if animation==null:return
	pose_clock += delta
	crouch_amount = move_toward(crouch_amount,1.0 if crouch_target else 0.0,delta*5)
	root_model.position = rest_position + Vector3(0,-.43 if seated else -.45*crouch_amount,0)
	if moving:
		movement_elapsed+=delta
		if movement_elapsed>=movement_interval:
			sample_pose(movement_elapsed);movement_elapsed=0
		return
	idle_elapsed+=delta
	if idle_elapsed>=.1:
		sample_pose(idle_elapsed)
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
	if id in ["batista","debra","masuka","doakes","matthews"]:
		review_paper=MeshInstance3D.new();var sheet=BoxMesh.new();sheet.size=Vector3(.245,.008,.31)
		var paper=StandardMaterial3D.new();paper.albedo_color=Color("ddd5bb")
		review_paper.mesh=sheet;review_paper.material_override=paper;review_paper.position=Vector3(0,1.12,.27)
		review_paper.visible=false;add_child(review_paper)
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
	rest_position = root_model.position
	var rigs := root_model.find_children("*","Skeleton3D",true,false)
	if not rigs.is_empty():
		skeleton = rigs[0]
		for i in skeleton.get_bone_count(): bone_ids[skeleton.get_bone_name(i).trim_prefix("mixamorig_").trim_prefix("mixamorig:")] = i
	var players := root_model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty(): animation = players[0]
	if animation!=null:
		animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		idle_elapsed=-float(get_instance_id()%7)*(.1/7)
	set_motion(false)
func set_motion(walking: bool) -> void:
	set_activity("Walk" if walking else "Idle")
func set_activity(value: String) -> void:
	if value==activity and animation!=null and not animation.current_animation.is_empty():return
	activity=value;moving=value=="Walk"
	if is_instance_valid(review_paper):review_paper.visible=value=="Review"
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
func set_speaking(value: bool, listener: Node3D = null) -> void:
	speaking = value
	look_target = listener if value else null
func sample_pose(elapsed: float) -> void:
	# Some clips leave forearms, feet and spine unkeyed. Undo only our own
	# procedural offsets before sampling so those bones never accumulate drift.
	for index in original_rotations:
		skeleton.set_bone_pose_rotation(index,original_rotations[index])
	original_rotations.clear()
	animation.advance(elapsed)
	apply_pose()

func rotate_pose(bone: String, axis: Vector3, angle: float) -> void:
	if is_zero_approx(angle) or not bone_ids.has(bone): return
	var index: int = bone_ids[bone]
	if not original_rotations.has(index): original_rotations[index] = skeleton.get_bone_pose_rotation(index)
	var parent := skeleton.get_bone_parent(index)
	var parent_basis := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var extra := parent_basis.inverse()*Basis(axis,angle)*parent_basis
	skeleton.set_bone_pose_rotation(index,extra.get_rotation_quaternion()*skeleton.get_bone_pose_rotation(index))
func point_arm(joint: String, next: String, direction: Vector3) -> void:
	var natural := skeleton.get_bone_global_pose(bone_ids[next]).origin - skeleton.get_bone_global_pose(bone_ids[joint]).origin
	var arc := Quaternion(natural.normalized(),direction.normalized())
	if arc.get_angle()>.0001: rotate_pose(joint,arc.get_axis(),arc.get_angle())

func apply_pose() -> void:
	if skeleton == null: return
	# Additive pose offsets run only at the staggered sample rate.
	for side in ["Left","Right"]:
		# Local forward is +Z. Rotate thighs forward and shins back toward the floor.
		if seated or crouch_amount > 0:
			rotate_pose(side+"UpLeg",Vector3.RIGHT,-1.51 if seated else -1.12*crouch_amount)
			rotate_pose(side+"Leg",Vector3.RIGHT,1.51 if seated else 2.12*crouch_amount)
			if not seated: rotate_pose(side+"Foot",Vector3.RIGHT,-crouch_amount)
	var reading := activity == "Review" and is_instance_valid(review_paper)
	rotate_pose("Spine1",Vector3.RIGHT,.13*crouch_amount + (.09 if reading else 0.0))
	if reading:
		for side in ["Left","Right"]:
			var sign_x := 1.0 if side == "Left" else -1.0
			point_arm(side+"Arm",side+"ForeArm",Vector3(.15*sign_x,-1,.35))
			point_arm(side+"ForeArm",side+"Hand",Vector3(-.45*sign_x,.35,1))
		var midpoint := Vector3.ZERO
		for hand in ["LeftHand","RightHand"]:
			midpoint += skeleton.to_global(skeleton.get_bone_global_pose(bone_ids[hand]).origin)*.5
		review_paper.position = to_local(midpoint)+Vector3(0,.032,.04)
		review_paper.rotation.x = -.77+.035*sin(pose_clock*1.9)
		rotate_pose("Head",Vector3.RIGHT,.08 if speaking else .32)
	# Moving colleagues turn at the body. Fixed or seated speakers look across their work.
	var turn := 0.0
	if is_instance_valid(look_target) and not has_meta("routine_controlled"):
		var toward := to_local(look_target.global_position)
		turn = clampf(atan2(toward.x,toward.z),-1.03,1.03)
	speaking_turn = lerpf(speaking_turn,turn,.34)
	if absf(speaking_turn)>.001:
		rotate_pose("Spine2",Vector3.UP,speaking_turn*.36)
		rotate_pose("Head",Vector3.UP,speaking_turn*.64)
	if speaking or activity == "Talk":
		rotate_pose("Head",Vector3.RIGHT,sin(pose_clock*3.7)*.025)
		rotate_pose("RightForeArm",Vector3.RIGHT,sin(pose_clock*2.2)*.07)
	elif not moving:
		rotate_pose("Head",Vector3.UP,sin(pose_clock*.45+float(get_instance_id()%7))*.035)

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
