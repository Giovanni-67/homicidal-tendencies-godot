extends CharacterBody3D
const INTERACTION_REACH := 3.0
var camera: Camera3D
var pivot: Node3D
var cast: Node3D
var settings: RefCounted
var active := false
# Browser canvas focus is independent of panel/gameplay state and pointer lock.
var browser_input_focused := true
var third_person := false
var yaw := 0.0
var pitch := -0.12
var crouched := false
var lean := 0.0
var body_shape: CollisionShape3D
var suspicious_actions := 0
var last_peek := false
var crouch_blocked := false
var camera_shape := SphereShape3D.new()
func _ready() -> void:
	collision_layer = 4
	collision_mask = 9
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)
	body_shape = shape
	camera_shape.radius = .12
	pivot = Node3D.new()
	add_child(pivot)
	pivot.position.y = 1.62
	camera = Camera3D.new()
	pivot.add_child(camera)
	camera.fov = 72
	camera.near = .05
	camera.current = true
	cast = load("res://scripts/cast.gd").new()
	add_child(cast)
	cast.setup_identity("dexter")
	cast.rotation.y = PI
	cast.visible = false
func set_browser_input_focus(focused: bool) -> void:
	if browser_input_focused==focused:return
	browser_input_focused=focused
	if not focused:
		# A physical keyup may be delivered to the launcher, another tab or
		# an HTML input after blur. Release our own game/UI action states
		# instead of waiting for that keyup to reach the canvas.
		for action in InputMap.get_actions():
			if Input.is_action_pressed(action):Input.action_release(action)

func gameplay_input_active() -> bool:
	return active and browser_input_focused

func _unhandled_input(event: InputEvent) -> void:
	if not gameplay_input_active(): return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_captured_look(event)
	if event.is_action_pressed("camera"):
		third_person = not third_person
		if not third_person:cast.visible=false
	if event.is_action_pressed("crouch"): set_crouched(not crouched)
func _apply_captured_look(event: InputEventMouseMotion) -> void:
	# screen_relative is not multiplied by the viewport's content scale.
	var motion: Vector2 = event.screen_relative * (0.002 * settings.sensitivity)
	yaw -= motion.x
	# Invert only captured vertical mouse motion; named keyboard look keys
	# retain their direction and the same pitch limits.
	pitch = clampf(pitch + motion.y * (1.0 if settings.invert_mouse_y else -1.0), -1.2, 1.2)
func _apply_keyboard_look(delta: float) -> void:
	# Physical look keys remain usable with an unlocked pointer, including
	# browsers that grant pointer lock but fail to deliver relative motion.
	if not gameplay_input_active() or settings==null: return
	var horizontal := Input.get_axis("look_left","look_right") if InputMap.has_action("look_left") and InputMap.has_action("look_right") else 0.0
	var vertical := Input.get_axis("look_up","look_down") if InputMap.has_action("look_up") and InputMap.has_action("look_down") else 0.0
	var speed: float = 1.8*settings.sensitivity*maxf(0.0,delta)
	yaw -= horizontal*speed
	pitch = clampf(pitch-vertical*speed,-1.2,1.2)

func set_crouched(value: bool) -> void:
	crouch_blocked = false
	if not value:
		var query := PhysicsShapeQueryParameters3D.new()
		var standing := CapsuleShape3D.new()
		standing.radius = .28;standing.height = 1.7
		query.shape = standing
		# Ignore floor contact tolerance while conservatively testing headroom.
		query.transform = Transform3D(Basis.IDENTITY,global_position+Vector3(0,.875,0))
		query.collision_mask = collision_mask
		if not get_world_3d().direct_space_state.intersect_shape(query).is_empty():
			crouch_blocked = true
			return
	if value and not crouched: suspicious_actions+=1
	crouched = value
	body_shape.shape.height = 1.15 if crouched else 1.7
	body_shape.position.y = body_shape.shape.height/2
func eye_height() -> float:
	return 1.02 if crouched else 1.62
func view_origin() -> Vector3:
	return pivot.global_position
func safe_camera_offset(origin: Vector3, motion: Vector3) -> Vector3:
	if motion.length_squared()<.000001: return Vector3.ZERO
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = camera_shape
	query.transform = Transform3D(Basis.IDENTITY,origin)
	query.motion = motion
	query.collision_mask = collision_mask
	query.margin = .025
	var safe := get_world_3d().direct_space_state.cast_motion(query)
	return motion * maxf(0,safe[0]-.01)
func _physics_process(delta: float) -> void:
	_apply_keyboard_look(delta)
	rotation.y = yaw
	pivot.rotation.x = pitch
	var wish := Input.get_vector("left", "right", "forward", "back") if gameplay_input_active() else Vector2.ZERO
	var direction := transform.basis * Vector3(wish.x, 0, wish.y)
	var speed := 1.6 if crouched else 3.2
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor(): velocity.y -= 18.0 * delta
	else: velocity.y = -0.1
	move_and_slide()
	for i in range(get_slide_collision_count()):
		var collision:=get_slide_collision(i)
		if collision.get_normal().y<.7:set_meta("last_blocker",str(collision.get_collider().get_path())+" "+str(collision.get_normal()))
	# Drive the visible walk cycle from actual collision-resolved travel, not
	# the requested input. Tiny contact recovery must not restart walking;
	# genuine diagonal wall slides and crouch motion still animate.
	var travelled := get_position_delta()
	var travel_speed := Vector2(travelled.x,travelled.z).length()/maxf(delta,.0001)
	var walk_threshold := .05 if cast.moving else .10
	cast.set_motion(wish.length()>.05 and travel_speed>walk_threshold)
	var target_lean := 0.0
	if gameplay_input_active(): target_lean = (float(Input.is_action_pressed("peek_right")) - float(Input.is_action_pressed("peek_left"))) * 0.36
	var peeking := absf(target_lean)>.01
	if peeking and not last_peek: suspicious_actions+=1
	last_peek = peeking
	lean = move_toward(lean, target_lean, delta * 2.0)
	var anchor := global_position+Vector3(0,eye_height(),0)
	var safe_lean := safe_camera_offset(anchor,global_basis.x*lean)
	pivot.global_position = anchor+safe_lean
	pivot.rotation.z = -lean * 0.12
	cast.set_crouch(crouched)
	var desired := Vector3(0.45, 0.25, 2.5) if third_person else Vector3.ZERO
	if third_person:
		desired = pivot.global_basis.inverse()*safe_camera_offset(pivot.global_position,pivot.global_basis*desired)
	camera.position = desired
	# Keep the world sweep solid. Only the owning avatar is hidden when the
	# shortened boom enters its head/torso; hysteresis prevents edge flicker.
	if not third_person or desired.length()<.75:cast.visible=false
	elif desired.length()>.9:cast.visible=true
func reachable_focus(hit: Dictionary) -> Dictionary:
	if hit.is_empty() or not hit.collider.has_meta("interaction"): return {}
	if global_position.distance_to(hit.position) > INTERACTION_REACH: return {}
	# A third-person camera must not interact around cover that blocks Dexter.
	var physical := PhysicsRayQueryParameters3D.create(global_position + Vector3(0,1.3,0),hit.position,1)
	physical.exclude = [hit.collider.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(physical).is_empty(): return {}
	return {"id":hit.collider.get_meta("interaction"),"label":hit.collider.get_meta("label")}

func nearby_talk_focus(start: Vector3, forward: Vector3) -> Dictionary:
	# Give nearby *visible* coworkers a small target cone. This never selects
	# documents, props, NPCs out of reach or characters behind walls. A precise
	# direct interaction always takes priority. Ambiguous near-ties don't select.
	var best := {}
	var best_dot := cos(deg_to_rad(17.0))
	var second_dot := -1.0
	var space := get_world_3d().direct_space_state
	for target in get_tree().get_nodes_in_group("metro_talk_target"):
		if not is_instance_valid(target) or not target is CollisionObject3D or not target.has_meta("interaction"): continue
		var center: Vector3 = target.global_position + Vector3(0,1.12,0)
		if global_position.distance_to(center) > INTERACTION_REACH: continue
		var alignment := forward.dot((center-start).normalized())
		if alignment < cos(deg_to_rad(17.0)): continue
		var view := PhysicsRayQueryParameters3D.create(start,center,3)
		var hit := space.intersect_ray(view)
		if hit.is_empty() or hit.collider != target:continue
		var result := reachable_focus(hit)
		if result.is_empty():continue
		if alignment > best_dot:
			second_dot = best_dot if not best.is_empty() else -1.0
			best_dot=alignment;best=result
		else:second_dot=maxf(second_dot,alignment)
	if second_dot>=0.0 and best_dot-second_dot<.012:return {}
	return best

# Only the two visible, grouped home desk targets use a wider local aim cone.
# This supports keyboard/portrait play without extending reach or selecting a
# tiny notebook through furniture. The direct ray always wins first.
func nearby_home_task_focus(start:Vector3,forward:Vector3)->Dictionary:
	var best:Dictionary={}
	var best_alignment:=cos(deg_to_rad(30.0))
	var second:float=-1.0
	var space:=get_world_3d().direct_space_state
	for target in get_tree().get_nodes_in_group("apartment_task_target"):
		if not is_instance_valid(target) or not target is StaticBody3D or target.get_meta("interaction","") not in ["home_notes","home_phone"]:continue
		var center:Vector3=target.to_global(target.get_meta("task_marker_offset",Vector3.ZERO))
		if global_position.distance_to(center)>2.4:continue
		var alignment:=forward.dot((center-start).normalized())
		if alignment<cos(deg_to_rad(30.0)):continue
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(start,center,3))
		if hit.is_empty() or hit.collider!=target:continue
		var result:=reachable_focus(hit)
		if result.is_empty():continue
		if alignment>best_alignment:
			second=best_alignment if not best.is_empty() else -1.0
			best_alignment=alignment;best=result
		else:second=maxf(second,alignment)
	if second>=0.0 and best_alignment-second<.025:return {}
	return best

func focus_hit() -> Dictionary:
	var start := camera.global_position
	var forward := -camera.global_basis.z
	# The rear camera starts behind the player; extra ray length is only view
	# distance. Both direct and assisted targets share physical reach and LOS.
	var ray_length := INTERACTION_REACH + (start.distance_to(global_position) if third_person else 0.0)
	var query := PhysicsRayQueryParameters3D.create(start,start+forward*ray_length,3)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider.has_meta("interaction"):
		return reachable_focus(hit)
	var home:=nearby_home_task_focus(start,forward)
	return home if not home.is_empty() else nearby_talk_focus(start,forward)
