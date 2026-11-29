extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func _initialize() -> void:call_deferred("verify")
func verify() -> void:
	var state=load("res://scripts/wetland_state.gd").new()
	var original=load("res://scripts/case_state.gd").new()
	check(not state.lead_ready(original),"Travel is evidence gated")
	check(not state.collect("unknown"),"Unknown clue rejected")
	for id in ["survey_log","tracks","field_lead","cooler_tag"]:check(state.collect(id),"Nonlinear clue accepted")
	check(not state.collect("cooler_tag"),"Duplicate evidence is idempotent")
	check(not state.lead_ready(original),"Supplement alone does not supply the source chain")
	original.collect("file");original.collect("lab")
	check(state.lead_ready(original),"Physical records unlock travel")
	check(not state.conclude(),"Uncompared evidence does not resolve case")
	check(state.compare(),"Two independent clues support comparison")
	state.premature=true
	check(not state.conclude(),"Premature allegation requires extra verification")
	state.collect("screening");check(state.conclude(),"Wrong deduction remains recoverable")
	state.location="swamp";check(state.save_to("user://wetland-test.json"),"Native save works")
	var restored=load("res://scripts/wetland_state.gd").new()
	check(restored.load_from("user://wetland-test.json") and restored.record()==state.record(),"All new state survives reload")
	var file=FileAccess.open("user://wetland-test.json",FileAccess.WRITE);file.store_string('{"version":1,"evidence":[],"completed":true}');file.close()
	check(not restored.load_from("user://wetland-test.json") and restored.finding,"Malformed state rejected atomically")
	check(original.stage==2,"Follow-up does not mutate original case")
	var swamp=load("res://scripts/wetland.gd").new();root.add_child(swamp)
	await physics_frame;await physics_frame
	var space=swamp.get_world_3d().direct_space_state
	var bark_batches:=0
	var leaf_batches:=0
	for child in swamp.get_children():
		if child is MultiMeshInstance3D:
			var color: Color=child.material_override.albedo_color
			if color==Color("65533c"):bark_batches+=1
			if color==Color("3e552f"):leaf_batches+=1
	check(bark_batches>=2 and leaf_batches>=2,"Bark and leaves retain separate surface materials in both tree families")
	var ground=PhysicsRayQueryParameters3D.create(Vector3(0,2,12),Vector3(0,-1,12),1)
	check(not space.intersect_ray(ground).is_empty(),"Arrival boardwalk has solid collision")
	var cover=PhysicsRayQueryParameters3D.create(Vector3(5.3,.8,-4),Vector3(5.3,.8,-9),16)
	check(not space.intersect_ray(cover).is_empty(),"Natural cover blocks sight at crouch height")
	var player=load("res://scripts/player.gd").new();player.settings=load("res://scripts/game_settings.gd").new("user://wetland-test-controls.cfg");root.add_child(player);player.position=Vector3(0,.2,12)
	await swamp.initialize(player,state)
	check(swamp.initialized and swamp.navigation.path(Vector3(4,0,-4),Vector3(7,0,-10)).size()>0,"Survey patrol has physical navigation")
	check(swamp.ambience.size()==4 and swamp.footsteps.stream!=null,"All credited sound streams load")
	player.active=true
	Input.action_press("forward")
	for i in range(180):await physics_frame
	Input.action_release("forward")
	check(player.position.z<5.5,"Continuous boardwalk must not snag the capsule at plank seams")
	Input.action_press("back")
	for i in range(180):await physics_frame
	Input.action_release("back")
	check(player.position.z>10,"Ramp must allow returning to the boardwalk")
	# Geometry fixtures supplement, not replace, the fresh browser input route.
	for fixture in [[Vector3(-4,.03,5.6),0.0,-.35,false,"screening"],[Vector3(-2,.03,-8.4),0.0,-.55,false,"cooler_tag"],[Vector3(7,.03,-12.5),PI,-.06,true,"survey_log"],[Vector3(7,.03,-9.2),0.0,-.35,false,"survey_log"],[Vector3(0,.16,13.1),PI,-.2,false,"wetland_return"]]:
		player.position=fixture[0];player.yaw=fixture[1];player.pitch=fixture[2];player.set_crouched(fixture[3]);player.velocity=Vector3.ZERO
		for i in range(5):await physics_frame
		check(player.focus_hit().get("id")==fixture[4],"Physical interaction reachable: "+fixture[4])
	print("WETLAND PASS / failures ",failures)
	quit(0 if failures==0 else 1)
