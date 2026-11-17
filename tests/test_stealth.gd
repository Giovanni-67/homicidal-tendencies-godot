extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func _initialize():call_deferred("verify")
func verify():
	var sensor_script=load("res://scripts/perception.gd")
	var guard_script=load("res://scripts/guard.gd")
	var social_script=load("res://scripts/social_state.gd")
	if sensor_script==null or guard_script==null or social_script==null:
		push_error("Stealth modules missing");quit(1);return
	var room=load("res://scripts/room_kit.gd").new();root.add_child(room)
	room.box(Vector3(0,-.12,0),Vector3(16,.2,16),room.dark,true)
	var cover=room.box(Vector3(0,.7,0),Vector3(3,1.4,.6),room.dark,true)
	var target=load("res://scripts/player.gd").new()
	target.settings=load("res://scripts/game_settings.gd").new("user://stealth-test-controls.cfg")
	root.add_child(target);target.position=Vector3(0,0,1)
	await physics_frame;await physics_frame
	var sensor=sensor_script.new()
	var space=room.get_world_3d().direct_space_state
	sensor.sample(space,Vector3(0,1.65,-3),Vector3.BACK,target)
	check(sensor.can_see,"Standing head is visible over low cover")
	target.set_crouched(true);await physics_frame
	sensor.sample(space,Vector3(0,1.65,-3),Vector3.BACK,target)
	check(not sensor.can_see,"Actual low cover hides crouched head/chest")
	var last=sensor.last_known_position
	target.position.x=.3;sensor.sample(space,Vector3(0,1.65,-3),Vector3.BACK,target)
	check(sensor.last_known_position==last,"Hidden player does not update last-known position")
	cover.queue_free();await physics_frame;await physics_frame
	sensor.sample(space,Vector3(0,1.65,-3),Vector3.BACK,target)
	check(sensor.can_see,"Crouching in the open is visible")
	sensor.sample(space,Vector3(0,1.65,-3),Vector3.FORWARD,target)
	check(not sensor.can_see,"Vision cone excludes targets behind observer")
	sensor.sample(space,Vector3(0,1.65,-30),Vector3.BACK,target)
	check(not sensor.can_see,"Detection respects range")
	var social=social_script.new()
	for i in range(5):social.observe_action(i+1)
	check(social.scrutiny>0 and social.suspicion>0,"Repeated suspicious actions increase scrutiny")
	var suspicion=social.suspicion
	check(social.credit_work("file") and social.suspicion<suspicion,"Legitimate work reduces suspicion")
	check(not social.credit_work("file"),"Repeated document views cannot farm trust")
	social.tick(0,false,true)
	check(social.allegation_noted and social.suspicion>=15,"Outstanding case allegations retain professional concern")
	check(social.save_to("user://test-social.json"),"Social state saves")
	var loaded=social_script.new()
	check(loaded.load_from("user://test-social.json") and loaded.scrutiny==social.scrutiny and loaded.work_credits==social.work_credits,"Social state survives reload")
	var f=FileAccess.open("user://test-social.json",FileAccess.WRITE);f.store_string('{"version":1,"suspicion":-1}');f.close()
	check(not loaded.load_from("user://test-social.json") and loaded.work_credits==social.work_credits,"Malformed social save rejected atomically")
	var navigation=load("res://scripts/navigation_grid.gd").new()
	navigation.build(space,Rect2(-7,-7,14,14))
	var guard=guard_script.new();root.add_child(guard)
	guard.target=target;guard.navigation=navigation
	guard.route=PackedVector3Array([Vector3(0,0,-3),Vector3(3,0,-3)])
	guard.position=Vector3(0,0,-3);guard.rotation.y=PI
	target.position=Vector3(0,0,1);target.set_crouched(false)
	guard.enabled=true
	for i in range(300):await physics_frame
	check(guard.peak_awareness>40,"Actual visible player builds awareness over time")
	# The guard has moved while investigating: put cover between its current
	# position and the retreating player, rather than behind the guard's back.
	target.position=Vector3(0,0,5)
	var wall=room.box(Vector3(0,1.5,2),Vector3(14,3,.3),room.dark,true)
	await physics_frame;await physics_frame
	for i in range(40):await physics_frame
	check(not guard.sensor.can_see,"Solid wall occludes guard")
	var known=guard.sensor.last_known_position
	target.position=Vector3(4,0,5)
	for i in range(100):await physics_frame
	check(guard.sensor.last_known_position==known,"Searching guard cannot track through walls")
	check(guard.awareness<guard.peak_awareness,"Awareness decreases after hiding")
	for i in range(1100):await physics_frame
	check(guard.mode in ["Patrolling","Observing","Returning"],"Search eventually returns to normal")
	wall.queue_free()
	await physics_frame;await physics_frame
	var counter=room.box(Vector3(0,.65,4),Vector3(2,1.3,.35),room.teal,true)
	target.position=Vector3(0,0,4.65);guard.position=Vector3(0,0,3.4);guard.rotation.y=PI
	guard.mode="Pursuing";guard.awareness=100;guard.caught_sent=false;guard.sensor.until_sample=0
	var captures: Array=[]
	guard.caught.connect(func():captures.append(true))
	for i in range(12):await physics_frame
	check(captures.is_empty(),"An observer cannot reach the player through a low solid counter")
	counter.queue_free();await physics_frame;await physics_frame
	for i in range(12):await physics_frame
	check(not captures.is_empty(),"A nearby visible player can be reached after the physical barrier is removed")
	guard.queue_free();target.queue_free();room.queue_free()
	await physics_frame;await physics_frame
	var exercise=load("res://scripts/archive_exercise.gd").new();root.add_child(exercise)
	var exercise_player=load("res://scripts/player.gd").new();exercise_player.settings=load("res://scripts/game_settings.gd").new("user://stealth-test-controls.cfg");root.add_child(exercise_player)
	exercise_player.position=Vector3(-6,.1,4.8)
	await exercise.initialize(exercise_player,social_script.new())
	for i in range(exercise.guard.route.size()):
		var goal: Vector3=exercise.guard.route[(i+1)%exercise.guard.route.size()]
		var route: PackedVector3Array=exercise.navigation.path(exercise.guard.route[i],goal)
		check(not route.is_empty() and route[-1].distance_to(goal)<.45,"Every authored archive patrol segment must be represented by navigation")
	exercise_player.position=Vector3(-7.8,0,-.16)
	await physics_frame
	var aisle_sensor=sensor_script.new()
	aisle_sensor.sample(exercise.get_world_3d().direct_space_state,Vector3(4,1.65,-.5),Vector3.LEFT,exercise_player)
	check(not aisle_sensor.can_see,"Joined west cabinets provide continuous real cover without a sight slit")
	print("PERCEPTION, SOCIAL PERSISTENCE AND GUARD PHYSICS: ","PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)
