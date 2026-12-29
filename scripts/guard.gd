extends CharacterBody3D
signal caught
var target: CharacterBody3D
var navigation: RefCounted
var sensor=preload("res://scripts/perception.gd").new()
var route := PackedVector3Array()
var enabled := false
var restricted_z := INF
var restricted_bounds := Rect2()
var role_label := "ARCHIVE OBSERVER"
var authorized := false
var mode := "Patrolling"
var awareness := 0.0
var peak_awareness := 0.0
var mode_time := 0.0
var waypoint := 0
var path := PackedVector3Array()
var path_index := 0
var repath := 0.0
var stuck_time := 0.0
var previous_position := Vector3.ZERO
var failures_to_path := 0
var search_turn := 0
var caught_sent := false
var model: Node3D
var label: Label3D
func _ready() -> void:
	collision_layer=8;collision_mask=13
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new();capsule.radius=.28;capsule.height=1.75
	collision.shape=capsule;collision.position.y=.875;add_child(collision)
	model=preload("res://scripts/cast.gd").new();add_child(model)
	model.setup_identity("quinn");model.rotation.y=PI
	label=Label3D.new();label.position.y=2.05;label.font_size=24;label.pixel_size=.008
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;add_child(label)
	previous_position=position
func change_mode(next: String) -> void:
	if mode==next:return
	mode=next;mode_time=0;path=PackedVector3Array();path_index=0;repath=0;stuck_time=0;failures_to_path=0
func set_destination(destination: Vector3) -> void:
	path=navigation.path(global_position,destination);path_index=0;repath=.65
	if path.is_empty():failures_to_path+=1
func can_reach_target() -> bool:
	# Head visibility over low furniture is not physical contact. Sweep a body
	# volume before claiming the observer has reached someone across a counter.
	var shape := CapsuleShape3D.new();shape.radius=.27;shape.height=1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=shape;query.transform=Transform3D(Basis.IDENTITY,global_position+Vector3(0,.9,0))
	query.motion=Vector3(target.global_position.x-global_position.x,0,target.global_position.z-global_position.z)
	query.collision_mask=1;query.margin=.001
	return get_world_3d().direct_space_state.cast_motion(query)[0]>.99
func follow(destination: Vector3, delta: float, speed: float) -> bool:
	var flat := Vector3(destination.x-global_position.x,0,destination.z-global_position.z)
	if flat.length()<.45:return true
	repath-=delta
	if repath<=0:set_destination(destination)
	while path_index<path.size() and Vector2(path[path_index].x-position.x,path[path_index].z-position.z).length()<maxf(.15,speed*delta):path_index+=1
	if path_index<path.size():
		var direction := path[path_index]-position;direction.y=0;direction=direction.normalized()
		velocity.x=direction.x*speed;velocity.z=direction.z*speed
		rotation.y=lerp_angle(rotation.y,atan2(-direction.x,-direction.z),minf(1,delta*7))
	if Vector2(position.x-previous_position.x,position.z-previous_position.z).length()<.004:stuck_time+=delta
	else:stuck_time=0
	if stuck_time>2:
		failures_to_path+=1;repath=0;stuck_time=0
	return false
func _physics_process(delta: float) -> void:
	if not enabled or target==null or route.is_empty():velocity=Vector3.ZERO;return
	mode_time+=delta
	sensor.tick(delta,get_world_3d().direct_space_state,global_position+Vector3(0,1.65,0),-global_basis.z,target)
	var interested: bool=target.position.z<restricted_z or mode in ["Alerted","Pursuing"]
	if restricted_bounds.has_area():interested=restricted_bounds.has_point(Vector2(target.position.x,target.position.z)) or mode in ["Alerted","Pursuing"]
	if authorized:interested=false
	var visible: bool=sensor.can_see and interested
	if visible:
		var distance := global_position.distance_to(target.global_position)
		var crouch_factor := .65 if target.crouched else 1.0
		awareness=minf(100,awareness+delta*(23+maxf(0,8-distance)*3)*sensor.visibility*crouch_factor)
	else:awareness=maxf(0,awareness-delta*(6 if mode in ["Alerted","Pursuing"] else 13))
	peak_awareness=maxf(peak_awareness,awareness)
	if awareness>=100 and mode not in ["Alerted","Pursuing"]:change_mode("Alerted")
	elif mode in ["Patrolling","Observing"] and awareness>=15:change_mode("Suspicious")
	velocity.x=0;velocity.z=0
	match mode:
		"Patrolling":
			if follow(route[waypoint],delta,1.25):change_mode("Observing")
			elif failures_to_path>=2:waypoint=(waypoint+1)%route.size();change_mode("Observing")
		"Observing":
			rotation.y+=sin(mode_time*2)*delta*.35
			if mode_time>1.4:waypoint=(waypoint+1)%route.size();change_mode("Patrolling")
		"Suspicious":
			var direction: Vector3=sensor.last_known_position-global_position
			rotation.y=lerp_angle(rotation.y,atan2(-direction.x,-direction.z),minf(1,delta*3))
			if mode_time>1.0:change_mode("Investigating")
		"Investigating":
			if follow(sensor.last_known_position,delta,1.5) or mode_time>6 or failures_to_path>=2:change_mode("Searching")
		"Alerted":
			if mode_time>.8:change_mode("Pursuing" if visible else "Investigating")
		"Pursuing":
			follow(sensor.last_known_position,delta,2.2)
			if not visible and mode_time>.4:change_mode("Investigating")
			elif visible and global_position.distance_to(target.global_position)<1.45 and not caught_sent and can_reach_target():
				caught_sent=true;caught.emit()
		"Searching":
			rotation.y+=delta*.9
			if mode_time>7:change_mode("Returning")
		"Returning":
			if follow(route[waypoint],delta,1.25) or mode_time>10:change_mode("Patrolling")
	previous_position=position
	if not is_on_floor():velocity.y-=18*delta
	else:velocity.y=-.1
	move_and_slide()
	model.set_motion(Vector2(velocity.x,velocity.z).length()>.1)
	refresh_status_label()

func refresh_status_label() -> void:
	# Returning to a patrol route is not an outstanding warning once the
	# player's lawful supervised inspection has been authorized.
	if not is_instance_valid(label):return
	label.visible=not authorized and mode not in ["Patrolling","Observing"]
	label.text=role_label+" / "+mode.to_upper()
