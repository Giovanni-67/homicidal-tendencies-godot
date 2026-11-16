extends CharacterBody3D
var camera: Camera3D
var pivot: Node3D
var cast: Node3D
var settings: RefCounted
var active := false
var third_person := false
var yaw := 0.0
var pitch := -0.12
var crouched := false
var lean := 0.0
func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)
	pivot = Node3D.new()
	add_child(pivot)
	pivot.position.y = 1.62
	camera = Camera3D.new()
	pivot.add_child(camera)
	camera.fov = 72
	camera.current = true
	cast = load("res://scripts/cast.gd").new()
	add_child(cast)
	cast.setup("res://assets/characters/Player.glb")
	cast.rotation.y = PI
	cast.visible = false
func _unhandled_input(event: InputEvent) -> void:
	if not active: return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.002 * settings.sensitivity
		pitch = clampf(pitch - event.relative.y * 0.002 * settings.sensitivity, -1.2, 1.2)
	if event.is_action_pressed("camera"):
		third_person = not third_person
		cast.visible = third_person
	if event.is_action_pressed("crouch"): crouched = not crouched
func _physics_process(delta: float) -> void:
	rotation.y = yaw
	pivot.rotation.x = pitch
	var wish := Input.get_vector("left", "right", "forward", "back") if active else Vector2.ZERO
	var direction := transform.basis * Vector3(wish.x, 0, wish.y)
	var speed := 1.6 if crouched else 3.2
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor(): velocity.y -= 18.0 * delta
	else: velocity.y = -0.1
	move_and_slide()
	cast.set_motion(wish.length() > 0.05)
	var target_lean := 0.0
	if active: target_lean = (float(Input.is_action_pressed("peek_right")) - float(Input.is_action_pressed("peek_left"))) * 0.36
	# Only move the view sideways when the camera sweep is unobstructed.
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3(0,1.4,0), global_position + Vector3(0,1.4,0) + global_basis.x * target_lean, 1)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty(): target_lean = 0.0
	lean = move_toward(lean, target_lean, delta * 2.0)
	pivot.position = Vector3(lean, 1.15 if crouched else 1.62, 0)
	pivot.rotation.z = -lean * 0.12
	var desired := Vector3(0.45, 0.25, 2.5) if third_person else Vector3.ZERO
	if third_person:
		var boom := PhysicsRayQueryParameters3D.create(pivot.global_position, pivot.to_global(desired), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(boom)
		if not hit.is_empty(): desired = pivot.to_local(hit.position) * 0.9
	camera.position = desired
func focus_hit() -> Dictionary:
	var start := camera.global_position
	var end := start - camera.global_basis.z * 3.0
	var query := PhysicsRayQueryParameters3D.create(start, end, 3)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider.has_meta("interaction"): return {}
	if global_position.distance_to(hit.position) > 3.0: return {}
	# A third-person camera must not interact around cover that blocks Dexter.
	var physical := PhysicsRayQueryParameters3D.create(global_position + Vector3(0,1.3,0), hit.position, 1)
	physical.exclude = [hit.collider.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(physical).is_empty(): return {}
	return {"id":hit.collider.get_meta("interaction"),"label":hit.collider.get_meta("label")}
