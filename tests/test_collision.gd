extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok: push_error(message);failures+=1
func _initialize(): call_deferred("verify")
func verify():
	var office=load("res://scripts/office.gd").new()
	root.add_child(office)
	var player=load("res://scripts/player.gd").new()
	player.settings=load("res://scripts/game_settings.gd").new("user://collision-test-controls.cfg")
	root.add_child(player)
	await physics_frame;await physics_frame
	var space=office.get_world_3d().direct_space_state
	check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0,.6,5),Vector3(0,.6,3.7),1)).is_empty(),"Office chairs need solid collision")
	check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-10.8,.4,1),Vector3(-10.8,.4,-.3),1)).is_empty(),"Lab stools need solid collision")
	check(office.get_node_or_null("WorkstationDivider_2_1_3")!=null,"Divider must have a stable auditable identity")
	# Hold actual movement into the visible divider, then repeat crouched/leaning.
	player.position=Vector3(1,.1,3);player.yaw=0;player.active=true;player.third_person=true
	Input.action_press("right")
	for i in range(45): await physics_frame
	check(player.position.x<1.79,"Divider blocks standing body")
	check(not player.cast.moving and "idle" in player.cast.animation.current_animation.to_lower(),"A blocked third-person character must stop its walk cycle even while movement input is held")
	Input.action_press("peek_right")
	player.set_crouched(true)
	for i in range(30):await physics_frame
	check(player.position.x<1.79,"Crouch/peek cannot cross divider")
	check(not player.cast.moving,"Crouched movement blocked at a divider also remains planted")
	Input.action_release("right");Input.action_release("peek_right")
	player.set_crouched(true)
	# Point the third-person boom toward the divider at a low angle.
	player.third_person=true;player.yaw=-PI/2;player.pitch=.4
	for i in range(3):await physics_frame
	var camera_volume=PhysicsShapeQueryParameters3D.new()
	var sphere=SphereShape3D.new();sphere.radius=.1
	camera_volume.shape=sphere;camera_volume.collision_mask=1
	camera_volume.transform=Transform3D(Basis.IDENTITY,player.camera.global_position)
	check(space.intersect_shape(camera_volume).is_empty(),"Third-person camera volume must stay outside solids")
	# A desk and external wall must stop the body, while the existing corridor stays clear.
	player.position=Vector3(-8.6,.1,1.8);player.yaw=PI
	Input.action_press("forward")
	for i in range(40):await physics_frame
	Input.action_release("forward")
	check(player.position.z<2.32,"Desk blocks player capsule")
	player.position=Vector3(12,.1,0);player.yaw=0
	Input.action_press("right")
	for i in range(45):await physics_frame
	check(player.position.x<12.65,"External wall blocks player")
	check(not player.cast.moving,"External wall blocks walk animation even with held input")
	var slide_start: Vector3=player.position
	Input.action_press("forward")
	for i in range(15):await physics_frame
	check(player.position.z<slide_start.z-.12 and player.cast.moving and "walk" in player.cast.animation.current_animation.to_lower(),"Sliding diagonally along a blocking wall still animates actual travel")
	Input.action_release("right");Input.action_release("forward")
	player.set_crouched(false);player.position=Vector3(12.55,.1,0);player.yaw=PI/2;player.pitch=0;player.third_person=true
	player.third_person=false
	var camera_event := InputEventAction.new();camera_event.action="camera";camera_event.pressed=true
	player._unhandled_input(camera_event)
	check(not player.crouched,"Standing in the open is permitted")
	for i in range(3):await physics_frame
	camera_volume.transform.origin=player.camera.global_position
	check(space.intersect_shape(camera_volume).is_empty(),"Near-wall boom must protect the camera volume, not just its center ray")
	check(not player.cast.visible,"Compressed camera must not render inside Dexter's own head")
	var kit=load("res://scripts/room_kit.gd").new();root.add_child(kit)
	kit.box(Vector3(30,1.5,0),Vector3(2,.4,2),kit.dark,true)
	await physics_frame
	player.position=Vector3(30,.05,0);player.set_crouched(true);player.set_crouched(false)
	check(player.crouched and player.crouch_blocked,"Standing is rejected under a low solid overhang")
	var person := StaticBody3D.new();person.collision_layer=8;root.add_child(person)
	person.position=Vector3(36,1,0)
	var person_shape := CollisionShape3D.new();var person_box := BoxShape3D.new();person_box.size=Vector3(.6,2,.6);person_shape.shape=person_box;person.add_child(person_shape)
	player.position=Vector3(34.5,.1,0);player.set_crouched(false);player.yaw=PI/2;player.pitch=0;player.third_person=true
	for i in range(3):await physics_frame
	check(player.camera.global_position.x<35.6,"Camera boom must stop at a moving NPC collision layer")
	player.position=Vector3(38,.1,5)
	for i in range(3):await physics_frame
	check(player.cast.visible,"Dexter remains visible in an unobstructed third-person view")
	check(not player.cast.moving,"Gravity-only movement never starts a walk cycle")
	player.position=Vector3(-1,.1,-.4);player.yaw=PI/2;player.pitch=0
	Input.action_press("forward")
	var unblocked_frames := 0
	for i in range(8):
		await physics_frame
		if player.cast.moving:unblocked_frames+=1
	check(unblocked_frames>=7,"Unblocked movement maintains the walk cycle without idle flicker")
	Input.action_release("forward")
	for i in range(3):await physics_frame
	check(not player.cast.moving,"Released input returns to planted idle")
	check(space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-5.3,1.4,-.4),Vector3(1.3,1.4,-.4),1)).is_empty(),"Main case corridor stays open")
	print("COLLISION AND CAMERA REGRESSION: ","PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)
